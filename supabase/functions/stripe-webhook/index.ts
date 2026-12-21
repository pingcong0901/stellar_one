// Stripe webhook for Stellar One. The only place where order payment status changes.
//
// Security:
//  * verify_jwt = false (Stripe does not send a Supabase JWT). Every request must carry a valid
//    Stripe-Signature for STRIPE_WEBHOOK_SECRET, otherwise 400. Client callbacks are never trusted.
//  * Idempotent: each Stripe event.id is recorded in so_stripe_events inside the same transaction
//    that applies it, so redelivered events do not change orders or send notifications twice.
//
// Handled events: payment_intent.succeeded, payment_intent.payment_failed, charge.refunded.
//
// Secrets (Supabase › Edge Functions › Secrets):
//   STRIPE_SECRET_KEY      used to read the charge's balance transaction (Stripe fee)
//   STRIPE_WEBHOOK_SECRET  whsec_… from the Stripe Dashboard webhook endpoint
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { json, serviceClient } from "../_shared/supabase.ts";
import { verifyStripeSignature } from "./signature.ts";

const HANDLED = new Set(["payment_intent.succeeded", "payment_intent.payment_failed", "charge.refunded"]);

async function stripeFee(chargeId: string, secretKey: string): Promise<number | null> {
  const res = await fetch(
    `https://api.stripe.com/v1/charges/${encodeURIComponent(chargeId)}?expand[]=balance_transaction`,
    { headers: { Authorization: `Bearer ${secretKey}` } },
  );
  if (!res.ok) return null;
  const charge = await res.json();
  const fee = charge?.balance_transaction?.fee;
  return typeof fee === "number" ? fee : null;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const webhookSecret = Deno.env.get("STRIPE_WEBHOOK_SECRET");
  const secretKey = Deno.env.get("STRIPE_SECRET_KEY");
  const db = serviceClient();
  if (!webhookSecret || !secretKey || !db) return json({ error: "stripe_not_configured" }, 503);

  const payload = await req.text();
  const valid = await verifyStripeSignature(payload, req.headers.get("Stripe-Signature"), webhookSecret);
  if (!valid) return json({ error: "invalid_signature" }, 400);

  let event: { id?: string; type?: string; data?: { object?: Record<string, any> } };
  try {
    event = JSON.parse(payload);
  } catch {
    return json({ error: "invalid_body" }, 400);
  }
  const object = event.data?.object;
  if (!event.id || !event.type || !object) return json({ error: "invalid_event" }, 400);
  if (!HANDLED.has(event.type)) return json({ received: true, ignored: event.type });

  // Only PaymentIntents created by stripe-payment-sheet belong to Stellar One.
  if (event.type.startsWith("payment_intent.") && object.metadata?.app !== "stellar_one") {
    return json({ received: true, ignored: "not_stellar_one" });
  }

  // Stellar One only charges in MYR (stripe-payment-sheet creates every PaymentIntent with currency=myr).
  // Anything else is not ours / not expected: acknowledge so Stripe stops retrying, but never touch an order.
  if (object.currency !== "myr") {
    console.error("webhook unexpected currency", event.type, object.currency);
    return json({ received: true, ignored: "unexpected_currency" });
  }

  let result: unknown;
  let error: { code?: string; message?: string } | null = null;

  if (event.type === "payment_intent.succeeded") {
    // The PaymentIntent id is attached right after creation; re-attach from signed metadata in case that step failed.
    if (typeof object.metadata?.order_id === "string") {
      await db.rpc("so_attach_payment_intent", { p_order: object.metadata.order_id, p_payment_intent: object.id });
    }
    const fee = typeof object.latest_charge === "string" ? await stripeFee(object.latest_charge, secretKey) : null;
    if (fee === null) {
      // Balance transaction not ready yet: let Stripe retry so the commission base uses the real net amount.
      return json({ error: "fee_unavailable" }, 503);
    }
    ({ data: result, error } = await db.rpc("so_apply_payment_succeeded", {
      p_event_id: event.id,
      p_payment_intent: object.id,
      p_amount_received: object.amount_received,
      p_fee_sen: fee,
    }));
  } else if (event.type === "payment_intent.payment_failed") {
    ({ data: result, error } = await db.rpc("so_apply_payment_failed", {
      p_event_id: event.id,
      p_payment_intent: object.id,
    }));
  } else {
    // charge.refunded: object is the Charge; amount_refunded is cumulative.
    if (typeof object.payment_intent !== "string") return json({ received: true, ignored: "no_payment_intent" });
    ({ data: result, error } = await db.rpc("so_apply_charge_refunded", {
      p_event_id: event.id,
      p_payment_intent: object.payment_intent,
      p_amount_refunded: object.amount_refunded,
    }));
  }

  if (error) {
    // Nothing was committed (the event is recorded in the same transaction), so Stripe's retry is safe.
    console.error("webhook apply failed", event.type, error.code);
    return json({ error: "apply_failed" }, 500);
  }
  return json({ received: true, result });
});
