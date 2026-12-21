// deno test supabase/functions/stripe-webhook/signature_test.ts
import { signPayload, verifyStripeSignature } from "./signature.ts";

const secret = "whsec_test_only_not_a_real_secret";
const payload = JSON.stringify({ id: "evt_test", type: "payment_intent.succeeded" });
const now = 1_800_000_000;

function assert(cond: boolean, msg: string) {
  if (!cond) throw new Error(msg);
}

Deno.test("accepts a valid signature", async () => {
  const sig = await signPayload(payload, now, secret);
  assert(await verifyStripeSignature(payload, `t=${now},v1=${sig}`, secret, 300, now), "should accept");
});

Deno.test("accepts when one of several v1 signatures matches (secret rotation)", async () => {
  const sig = await signPayload(payload, now, secret);
  assert(await verifyStripeSignature(payload, `t=${now},v1=deadbeef,v1=${sig}`, secret, 300, now), "should accept");
});

Deno.test("rejects a tampered body", async () => {
  const sig = await signPayload(payload, now, secret);
  assert(!(await verifyStripeSignature(payload + " ", `t=${now},v1=${sig}`, secret, 300, now)), "should reject");
});

Deno.test("rejects a wrong secret", async () => {
  const sig = await signPayload(payload, now, "whsec_other");
  assert(!(await verifyStripeSignature(payload, `t=${now},v1=${sig}`, secret, 300, now)), "should reject");
});

Deno.test("rejects an old timestamp (replay)", async () => {
  const sig = await signPayload(payload, now - 301, secret);
  assert(!(await verifyStripeSignature(payload, `t=${now - 301},v1=${sig}`, secret, 300, now)), "should reject");
});

Deno.test("rejects missing or malformed headers", async () => {
  assert(!(await verifyStripeSignature(payload, null, secret, 300, now)), "null header");
  assert(!(await verifyStripeSignature(payload, "garbage", secret, 300, now)), "garbage header");
  assert(!(await verifyStripeSignature(payload, `t=${now}`, secret, 300, now)), "no v1");
});
