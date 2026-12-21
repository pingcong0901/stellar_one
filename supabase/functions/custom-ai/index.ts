// AI requirements advisor for the Custom page. Chats with the customer about
// what they want built and keeps a structured brief (service type, budget,
// timeline, features) that the app can drop straight into the request form.
//
// Security: verify_jwt = true (supabase/config.toml) + per-user rate limit. The conversation and
// brief are stored in so_ai_consultations / so_ai_messages, owned by the user from the token.
//
// Request:  POST { messages: [...], locale?: "zh"|"en"|"ms", consultationId?: uuid, disclaimerVersion?: string }
//           disclaimerVersion = the AI notice version the user accepted in the app (recorded once per consultation).
// Response: { reply, ready, brief, consultationId, disclaimer: { provider, required, privacyUrl, termsUrl } }
//
// Secret (Supabase › Edge Functions › Secrets): ANTHROPIC_API_KEY
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
// Pinned exact version (security review SO-M2); bump deliberately, never float.
import Anthropic from "npm:@anthropic-ai/sdk@1.18.0";
import type { SupabaseClient } from "npm:@supabase/supabase-js@2.49.4";
import { allowRequest, json, requireUser, serviceClient } from "../_shared/supabase.ts";

const RATE_WINDOW_SECONDS = 600;
const RATE_MAX = 30;

// Shown by the app next to every AI reply (third-party AI notice, M2).
const DISCLAIMER = {
  provider: "anthropic",
  required: true,
  privacyUrl: "https://www.stellartechstudio.com/legal/privacy",
  termsUrl: "https://www.stellartechstudio.com/legal/terms",
};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const SERVICES = ["app", "web", "system", "design"] as const;
const BUDGETS = ["< RM 5k", "RM 5k–20k", "RM 20k–50k", "RM 50k+"] as const;
const TIMELINES = ["1m", "3m", "flex"] as const;

const SYSTEM = `You are the requirements advisor inside Stellar One, the app of Stellar Tech Studio, a Malaysian software studio. Customers come to you before submitting a custom development request. Your job is to help them work out what they actually need, then hand the studio a clear brief.

What the studio builds:
- app: native iOS / Android apps
- web: websites, web apps, e-commerce stores
- system: business systems (POS, CRM, ERP, booking, inventory, dashboards, integrations)
- design: UI/UX design, branding for digital products
{{CATALOG}}

How to talk:
- Reply in the language the customer writes in (Chinese, English or Malay). If unclear, use the app language given in the first system note.
- Be warm, brief and concrete. Plain words, no jargon. At most about 80 words per reply.
- Ask at most two questions per reply, about the things that change scope most: who uses it, the core tasks, platforms, integrations (payments, existing systems), content/data, deadline, budget.
- Suggest features the customer may not have thought of, but mark them as optional.
- Never promise a fixed price, quote, discount or delivery date, and never state a product price: the studio confirms scope, price and timeline after reviewing the request. Budgets and timelines in the brief are only rough ranges.

The brief (always fill it with your best current understanding):
- title: short project name.
- service: the main service type.
- budget: the range that fits the scope you have heard (the customer's own number wins if they gave one).
- timeline: "1m" (within a month), "3m" (1–3 months) or "flex".
- features: the key features, each "must" or "nice" to have; keep names short.
- summary: 2–4 sentences the studio can act on, in the customer's language.
- ready: true once you know who it is for, the core features and the platform; the app then offers to fill the request form. You may keep refining after that.`;

const BRIEF_SCHEMA = {
  type: "object",
  additionalProperties: false,
  required: ["reply", "ready", "brief"],
  properties: {
    reply: { type: "string", description: "Your chat reply to the customer." },
    ready: { type: "boolean" },
    brief: {
      type: "object",
      additionalProperties: false,
      required: ["title", "service", "budget", "timeline", "features", "summary"],
      properties: {
        title: { type: "string" },
        service: { type: "string", enum: [...SERVICES] },
        budget: { type: "string", enum: [...BUDGETS] },
        timeline: { type: "string", enum: [...TIMELINES] },
        features: {
          type: "array",
          items: {
            type: "object",
            additionalProperties: false,
            required: ["name", "priority"],
            properties: {
              name: { type: "string" },
              priority: { type: "string", enum: ["must", "nice"] },
            },
          },
        },
        summary: { type: "string" },
      },
    },
  },
};

// Live catalogue (names and categories only; no prices) so the advisor can point to ready-made products.
async function catalogSection(db: SupabaseClient): Promise<string> {
  const { data, error } = await db
    .from("so_products")
    .select("name_en, category")
    .eq("is_active", true)
    .order("rank")
    .limit(40);
  if (error || !data?.length) return "";
  const lines = data.map((p: { name_en: string; category: string }) => `- ${p.name_en} (${p.category})`).join("\n");
  return `Ready-made packages listed in the app's Shop (refer to them by name only, without prices):\n${lines}\nIf one of these already covers the need, suggest it: it is usually faster than custom work.`;
}

type ChatMessage = { role: "user" | "assistant"; content: string };

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  const db = serviceClient();
  if (!Deno.env.get("ANTHROPIC_API_KEY") || !db) return json({ error: "ai_not_configured" }, 503);

  const user = await requireUser(req, db);
  if (!user) return json({ error: "unauthorized" }, 401);
  if (!(await allowRequest(db, `custom-ai:${user.id}`, RATE_WINDOW_SECONDS, RATE_MAX))) {
    return json({ error: "rate_limited" }, 429, { "Retry-After": String(RATE_WINDOW_SECONDS) });
  }

  let messages: ChatMessage[];
  let locale = "en";
  let consultationId: string | null = null;
  let disclaimerVersion: string | null = null;
  try {
    const body = await req.json();
    messages = body.messages;
    if (typeof body.locale === "string") locale = body.locale.slice(0, 16);
    if (typeof body.consultationId === "string") {
      if (!UUID.test(body.consultationId)) return json({ error: "invalid_body" }, 400);
      consultationId = body.consultationId;
    }
    if (typeof body.disclaimerVersion === "string") disclaimerVersion = body.disclaimerVersion.slice(0, 32);
  } catch {
    return json({ error: "invalid_body" }, 400);
  }
  const valid = Array.isArray(messages) && messages.length > 0 && messages.length <= 40 &&
    messages.every((m, i) =>
      (m?.role === "user" || m?.role === "assistant") &&
      typeof m.content === "string" && m.content.length > 0 && m.content.length <= 4000 &&
      (i % 2 === 0 ? m.role === "user" : m.role === "assistant")
    ) && messages[messages.length - 1].role === "user";
  if (!valid) return json({ error: "invalid_messages" }, 400);

  const client = new Anthropic(); // reads ANTHROPIC_API_KEY
  try {
    const response = await client.beta.messages.create({
      model: "claude-opus-5-5",
      max_tokens: 8000,
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
      system: SYSTEM.replace("{{CATALOG}}", await catalogSection(db)),
      messages: [
        { role: "user", content: `[App language: ${locale}]\n\n${messages[0].content}` },
        ...messages.slice(1),
      ],
      output_config: {
        effort: "low",
        format: { type: "json_schema", schema: BRIEF_SCHEMA },
      },
    } as any);

    if (response.stop_reason === "refusal") return json({ error: "refused" }, 422);
    if (response.stop_reason === "max_tokens") return json({ error: "too_long" }, 502);
    const text = response.content.find((b: { type: string }) => b.type === "text") as { text: string } | undefined;
    if (!text) return json({ error: "empty" }, 502);
    const result = JSON.parse(text.text);

    const { data: savedId, error: saveError } = await db.rpc("so_ai_record_turn", {
      p_user: user.id,
      p_consultation: consultationId,
      p_locale: locale,
      p_user_message: messages[messages.length - 1].content,
      p_reply: String(result.reply ?? ""),
      p_brief: result.brief ?? null,
      p_ready: result.ready === true,
      p_disclaimer_version: disclaimerVersion,
    });
    if (saveError) {
      if (String(saveError.message).includes("consultation_not_found")) return json({ error: "consultation_not_found" }, 404);
      console.error("save consultation failed", saveError.code);
      return json({ error: "save_failed" }, 500);
    }
    return json({ ...result, consultationId: savedId, disclaimer: DISCLAIMER });
  } catch (error) {
    if (error instanceof Anthropic.RateLimitError) return json({ error: "busy" }, 429);
    if (error instanceof Anthropic.APIError) {
      console.error("anthropic error", error.status, error.message);
      return json({ error: "ai_error" }, 502);
    }
    console.error("custom-ai failure", error);
    return json({ error: "ai_error" }, 500);
  }
});
