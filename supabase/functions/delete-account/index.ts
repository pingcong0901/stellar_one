// In-app account deletion (App Store 5.1.1(v) / Google Play account deletion policy).
//
// Security:
//  * verify_jwt = true (supabase/config.toml); the user is resolved from the token, never from the body.
//    A user can only delete their own account.
//  * Per-user rate limit (so_rate_limit_hit).
//  * The body must contain { confirm: "DELETE" } so a stray call cannot delete an account.
//
// Flow (see migration 20261222001000_so_account_deletion.sql):
//   1. so_prepare_account_deletion(uid): clears cart / favourites / addresses / AI chats / notifications,
//      anonymises the profile, cancels unpaid orders. Orders, invoices and projects are kept for
//      accounting but no longer linked to the person. Agents with unsettled commissions are refused.
//   2. auth.admin.deleteUser(uid): removes the login; so_profiles cascades.
//
// Request:  POST { confirm: "DELETE" }
// Response: 200 { deleted: true } | 400 confirm_required | 401 unauthorized
//           409 agent_has_unsettled_commissions | 429 rate_limited | 500 delete_failed | 503 not_configured
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { allowRequest, json, requireUser, serviceClient } from "../_shared/supabase.ts";

const RATE_WINDOW_SECONDS = 600;
const RATE_MAX = 5;

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const db = serviceClient();
  if (!db) return json({ error: "not_configured" }, 503);

  const user = await requireUser(req, db);
  if (!user) return json({ error: "unauthorized" }, 401);

  if (!(await allowRequest(db, `delete-account:${user.id}`, RATE_WINDOW_SECONDS, RATE_MAX))) {
    return json({ error: "rate_limited" }, 429, { "Retry-After": String(RATE_WINDOW_SECONDS) });
  }

  let confirm: unknown;
  try {
    confirm = (await req.json())?.confirm;
  } catch {
    return json({ error: "confirm_required" }, 400);
  }
  if (confirm !== "DELETE") return json({ error: "confirm_required" }, 400);

  const { error: prepError } = await db.rpc("so_prepare_account_deletion", { p_user: user.id });
  if (prepError) {
    if (prepError.message?.includes("agent_has_unsettled_commissions")) {
      return json({ error: "agent_has_unsettled_commissions" }, 409);
    }
    // unknown_user: the profile is already gone; still try to remove the login below.
    if (!prepError.message?.includes("unknown_user")) {
      console.error("delete-account prepare failed", prepError.code);
      return json({ error: "delete_failed" }, 500);
    }
  }

  const { error: authError } = await db.auth.admin.deleteUser(user.id);
  if (authError) {
    // Personal data is already cleared; the login removal can be retried by calling again.
    console.error("delete-account auth delete failed", authError.status);
    return json({ error: "delete_failed" }, 500);
  }
  return json({ deleted: true });
});
