// Shared helpers for Stellar One Edge Functions.
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are injected by the Supabase runtime.
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2.49.4";

export const json = (body: unknown, status = 200, headers: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json", ...headers } });

let admin: SupabaseClient | null = null;

/** Service-role client. Only used server-side; never returned to the app. */
export function serviceClient(): SupabaseClient | null {
  if (admin) return admin;
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) return null;
  admin = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
  return admin;
}

/** Resolves the signed-in user from the request's bearer token. Returns null when missing or invalid. */
export async function requireUser(req: Request, db: SupabaseClient): Promise<{ id: string; email?: string } | null> {
  const header = req.headers.get("Authorization") ?? "";
  const match = header.match(/^Bearer\s+(.+)$/i);
  if (!match) return null;
  const { data, error } = await db.auth.getUser(match[1]);
  if (error || !data?.user) return null;
  return { id: data.user.id, email: data.user.email ?? undefined };
}

/** Per-user fixed-window rate limit backed by so_rate_limits. Fails closed when the DB call errors. */
export async function allowRequest(db: SupabaseClient, key: string, windowSeconds: number, max: number): Promise<boolean> {
  const { data, error } = await db.rpc("so_rate_limit_hit", { p_key: key, p_window_seconds: windowSeconds, p_max: max });
  if (error) {
    console.error("rate limit error", error.code);
    return false;
  }
  return data === true;
}
