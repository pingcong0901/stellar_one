// Creates a Stripe PaymentIntent for the Stellar One cart and returns what the
// native PaymentSheet needs. The amount is always computed here from the
// server-side price list: the app only sends product ids and quantities.
//
// Secrets (Supabase › Edge Functions › Secrets):
//   STRIPE_SECRET_KEY       sk_test_… / sk_live_…
//   STRIPE_PUBLISHABLE_KEY  pk_test_… / pk_live_…
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const CURRENCY = "myr";

// Prices in RM. Keep in sync with the catalogue until products move to the database.
const PRICES: Record<string, { name: string; price: number }> = {
  pos: { name: "Stellar POS", price: 2999 },
  crm: { name: "Stellar CRM", price: 1899 },
  kiosk: { name: "Smart Kiosk K1", price: 4599 },
  printer: { name: "Receipt Printer P80", price: 459 },
  template: { name: "Aurora Web Template", price: 1299 },
  care: { name: "Stellar Care Plan", price: 2400 },
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const secretKey = Deno.env.get("STRIPE_SECRET_KEY");
  const publishableKey = Deno.env.get("STRIPE_PUBLISHABLE_KEY");
  if (!secretKey || !publishableKey) return json({ error: "stripe_not_configured" }, 503);

  let items: { id: string; quantity: number }[];
  let email: string | undefined;
  try {
    const body = await req.json();
    items = body.items;
    email = typeof body.email === "string" ? body.email : undefined;
  } catch {
    return json({ error: "invalid_body" }, 400);
  }
  if (!Array.isArray(items) || items.length === 0) return json({ error: "empty_cart" }, 400);

  let amount = 0;
  const summary: string[] = [];
  for (const item of items) {
    const product = PRICES[item?.id];
    const qty = Number(item?.quantity);
    if (!product || !Number.isInteger(qty) || qty < 1 || qty > 99) {
      return json({ error: "invalid_item", id: item?.id }, 400);
    }
    amount += Math.round(product.price * 100) * qty; // sen
    summary.push(`${item.id}x${qty}`);
  }

  const form = new URLSearchParams({
    amount: String(amount),
    currency: CURRENCY,
    "automatic_payment_methods[enabled]": "true",
    description: "Stellar One order",
    "metadata[items]": summary.join(","),
  });
  if (email) form.set("receipt_email", email);

  const res = await fetch("https://api.stripe.com/v1/payment_intents", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${secretKey}`,
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: form,
  });
  const intent = await res.json();
  if (!res.ok) {
    console.error("stripe error", intent?.error?.type, intent?.error?.code);
    return json({ error: "stripe_error", code: intent?.error?.code ?? null }, 502);
  }

  return json({
    paymentIntent: intent.client_secret,
    publishableKey,
    amount,
    currency: CURRENCY,
  });
});
