// AI requirements advisor for the Custom page. Chats with the customer about
// what they want built and keeps a structured brief (service type, budget,
// timeline, features) that the app can drop straight into the request form.
//
// Secret (Supabase › Edge Functions › Secrets): ANTHROPIC_API_KEY
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import Anthropic from "npm:@anthropic-ai/sdk";

const SERVICES = ["app", "web", "system", "design"] as const;
const BUDGETS = ["< RM 5k", "RM 5k–20k", "RM 20k–50k", "RM 50k+"] as const;
const TIMELINES = ["1m", "3m", "flex"] as const;

const SYSTEM = `You are the requirements advisor inside Stellar One, the app of Stellar Tech Studio, a Malaysian software studio. Customers come to you before submitting a custom development request. Your job is to help them work out what they actually need, then hand the studio a clear brief.

What the studio builds:
- app: native iOS / Android apps
- web: websites, web apps, e-commerce stores
- system: business systems (POS, CRM, ERP, booking, inventory, dashboards, integrations)
- design: UI/UX design, branding for digital products
Ready-made products it also sells: Stellar POS (RM 2,999), Stellar CRM (RM 1,899), Smart Kiosk K1 (RM 4,599), Receipt Printer P80 (RM 459), Aurora Web Template (RM 1,299), Stellar Care Plan maintenance (RM 2,400/yr). If one of these already solves the need, say so: it is cheaper and faster than custom work.

How to talk:
- Reply in the language the customer writes in (Chinese, English or Malay). If unclear, use the app language given in the first system note.
- Be warm, brief and concrete. Plain words, no jargon. At most about 80 words per reply.
- Ask at most two questions per reply, about the things that change scope most: who uses it, the core tasks, platforms, integrations (payments, existing systems), content/data, deadline, budget.
- Suggest features the customer may not have thought of, but mark them as optional.
- Never promise a fixed price or date; budgets and timelines are rough ranges for the studio to confirm.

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

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

type ChatMessage = { role: "user" | "assistant"; content: string };

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  if (!Deno.env.get("ANTHROPIC_API_KEY")) return json({ error: "ai_not_configured" }, 503);

  let messages: ChatMessage[];
  let locale = "en";
  try {
    const body = await req.json();
    messages = body.messages;
    if (typeof body.locale === "string") locale = body.locale.slice(0, 16);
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
      system: SYSTEM,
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
    return json(JSON.parse(text.text));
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
