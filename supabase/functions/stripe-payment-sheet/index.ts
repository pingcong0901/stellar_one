// Creates a Stellar One order and a Stripe PaymentIntent for it, and returns what
// the native PaymentSheet needs.
//
// Security:
//  * verify_jwt = true (supabase/config.toml); the user is resolved from the token, never from the body.
//  * Per-user rate limit (so_rate_limit_hit).
//  * Prices come only from so_products (so_create_order). Any price/amount field in the body is ignored.
//  * Order status is updated only by stripe-webhook (signed Stripe events), never by the app.
//
// Request:  POST { items: [{ sku: "…", quantity: 1 }], email?: "…" }   (`id` is accepted as an alias of `sku`)
// Response: { paymentIntent, publishableKey, amount, currency, orderId, orderNo, paymentStage }
//
// Secrets (Supabase › Edge Functions › Secrets):
//   STRIPE_SECRET_KEY       sk_test_… / sk_live_…
//   STRIPE_PUBLISHABLE_KEY  pk_test_… / pk_live_…
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { allowRequest, json, requireUser, serviceClient } from "../_shared/supabase.ts";

const CURRENCY = "myr";
const RATE_WINDOW_SECONDS = 60;
const RATE_MAX = 10;

// Apple App Store 3.1.3(e): goods and services consumed outside the app. Keep this explicit.
const DESCRIPTION =
  "Stellar Tech Studio - software development and technical services delivered outside the app (not digital content)";

const ORDER_ERRORS = ["empty_cart", "too_many_items", "invalid_item", "out_of_stock", "duplicate_item", "unknown_user"];

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const secretKey = Deno.env.get("STRIPE_SECRET_KEY");
  const publishableKey = Deno.env.get("STRIPE_PUBLISHABLE_KEY");
  const db = serviceClient();
  if (!secretKey || !publishableKey || !db) return json({ error: "stripe_not_configured" }, 503);

  const user = await requireUser(req, db);
  if (!user) return json({ error: "unauthorized" }, 401);

  if (!(await allowRequest(db, `payment-sheet:${user.id}`, RATE_WINDOW_SECONDS, RATE_MAX))) {
    return json({ error: "rate_limited" }, 429, { "Retry-After": String(RATE_WINDOW_SECONDS) });
  }

  let rawItems: unknown;
  let email: string | undefined;
  try {
    const body = await req.json();
    rawItems = body?.items;
    email = typeof body?.email === "string" && body.email.length <= 254 ? body.email : user.email;
  } catch {
    return json({ error: "invalid_body" }, 400);
  }
  if (!Array.isArray(rawItems) || rawItems.length === 0) return json({ error: "empty_cart" }, 400);

  // Only sku + quantity are forwarded; everything else in the body (price, amount, userId…) is dropped.
  const items = rawItems.map((item) => ({
    sku: typeof item?.sku === "string" ? item.sku : typeof item?.id === "string" ? item.id : null,
    quantity: item?.quantity,
  }));

  const { data: order, error: orderError } = await db.rpc("so_create_order", { p_user: user.id, p_items: items });
  if (orderError) {
    const [code, sku] = String(orderError.message ?? "").split(":");
    if (ORDER_ERRORS.includes(code)) return json({ error: code, id: sku || undefined }, 400);
    console.error("create order failed", orderError.code);
    return json({ error: "order_failed" }, 500);
  }

  const amount = Number(order.amount_due_sen);
  const form = new URLSearchParams({
    amount: String(amount),
    currency: CURRENCY,
    "automatic_payment_methods[enabled]": "true",
    description: DESCRIPTION,
    "metadata[order_id]": order.order_id,
    "metadata[order_no]": order.order_no,
    "metadata[user_id]": user.id,
    "metadata[payment_stage]": order.payment_stage,
    "metadata[app]": "stellar_one",
  });
  if (email) form.set("receipt_email", email);

  const res = await fetch("https://api.stripe.com/v1/payment_intents", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${secretKey}`,
      "Content-Type": "application/x-www-form-urlencoded",
      "Idempotency-Key": `so-order-${order.order_id}`,
    },
    body: form,
  });
  const intent = await res.json();
  if (!res.ok) {
    console.error("stripe error", intent?.error?.type, intent?.error?.code);
    await db.rpc("so_mark_order_failed", { p_order: order.order_id });
    return json({ error: "stripe_error", code: intent?.error?.code ?? null }, 502);
  }

  const { error: attachError } = await db.rpc("so_attach_payment_intent", {
    p_order: order.order_id,
    p_payment_intent: intent.id,
  });
  if (attachError) {
    console.error("attach payment intent failed", attachError.code);
    return json({ error: "order_failed" }, 500);
  }

  return json({
    paymentIntent: intent.client_secret,
    publishableKey,
    amount,
    currency: CURRENCY,
    orderId: order.order_id,
    orderNo: order.order_no,
    paymentStage: order.payment_stage,
  });
});
