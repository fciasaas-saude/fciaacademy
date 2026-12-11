import { timingSafeEqual } from "crypto";
import { createFileRoute } from "@tanstack/react-router";
import { z } from "zod";
import type { Json } from "@/integrations/supabase/types";
import { getPublicSiteUrl } from "@/lib/site-url";

const ASAAS_API_BASE = "https://api.asaas.com/v3";

const paymentSchema = z.object({
  id: z.string().min(1),
  status: z.string().optional(),
  value: z.number().optional(),
  billingType: z.string().optional(),
  dueDate: z.string().optional(),
  invoiceUrl: z.string().optional(),
  externalReference: z.string().optional().nullable(),
  paymentDate: z.string().optional().nullable(),
  confirmedDate: z.string().optional().nullable(),
});

const webhookSchema = z.object({
  id: z.string().optional(), // Asaas event id (evt_...)
  event: z.string().min(1),
  payment: paymentSchema,
});

const PAID_STATUSES = new Set(["received", "confirmed"]);
const ACADEMY_REF_RE = /^academy:([0-9a-fA-F-]{36}):([a-z0-9-]+)$/;

export const Route = createFileRoute("/api/public/webhooks/asaas")({
  server: {
    handlers: {
      OPTIONS: async () => new Response(null, { status: 204 }),
      POST: async ({ request }) => {
        const t0 = Date.now();
        const rid = crypto.randomUUID();
        try {
          const expectedToken = process.env.ASAAS_WEBHOOK_TOKEN;
          const receivedToken = request.headers.get("asaas-access-token") ?? "";
          if (!expectedToken || !safeEqual(receivedToken, expectedToken)) {
            console.warn("[asaas-webhook]", JSON.stringify({ rid, reason: "unauthorized_token" }));
            return new Response("Unauthorized", { status: 401 });
          }

          const rawBody = await request.text();
          const payload = webhookSchema.parse(JSON.parse(rawBody));
          const { supabaseAdmin } = await import("@/integrations/supabase/client.server");

          console.info("[asaas-webhook]", JSON.stringify({
            rid,
            event: payload.event,
            payment_id: payload.payment.id,
            status: payload.payment.status,
            external_reference: payload.payment.externalReference ?? null,
          }));

          const result = await processPaymentPayload(supabaseAdmin, payload);
          console.info("[asaas-webhook]", JSON.stringify({
            rid, ms: Date.now() - t0, result,
          }));
          return Response.json(result);
        } catch (err) {
          console.error("[asaas-webhook]", JSON.stringify({
            rid, ok: false, ms: Date.now() - t0,
            error: err instanceof Error ? err.message : String(err),
          }));
          throw err;
        }
      },
    },
  },
});

function safeEqual(received: string, expected: string): boolean {
  const receivedBuffer = Buffer.from(received);
  const expectedBuffer = Buffer.from(expected);
  return receivedBuffer.length === expectedBuffer.length && timingSafeEqual(receivedBuffer, expectedBuffer);
}

function parseAcademyReference(ref: string | null | undefined): { userId: string; courseSlug: string } | null {
  if (!ref) return null;
  const match = ACADEMY_REF_RE.exec(ref.trim());
  if (!match) return null;
  return { userId: match[1], courseSlug: match[2] };
}

async function processPaymentPayload(
  supabaseAdmin: Awaited<typeof import("@/integrations/supabase/client.server")>["supabaseAdmin"],
  payload: z.infer<typeof webhookSchema>,
) {
  const eventId = payload.id ?? `${payload.event}:${payload.payment.id}:${payload.payment.status ?? ""}`;

  const { error: insertEventError } = await supabaseAdmin.from("gateway_events").insert({
    provider: "asaas",
    event_id: eventId,
    event_type: payload.event,
    payment_id: payload.payment.id,
  });

  if (insertEventError) {
    // 23505 = unique_violation → already processed, ACK to stop retries.
    if ((insertEventError as { code?: string }).code === "23505") {
      return { ok: true, duplicate: true };
    }
    throw insertEventError;
  }

  const newStatus = normalizeAsaasStatus(payload.event, payload.payment.status);
  const paidAt = getPaidAt(newStatus, payload.payment.paymentDate, payload.payment.confirmedDate);

  let { data: existing, error: readError } = await supabaseAdmin
    .from("payments")
    .select("id, user_id, plan_id, course_id, status")
    .eq("provider", "asaas")
    .eq("provider_payment_id", payload.payment.id)
    .maybeSingle();

  if (readError) throw readError;

  // Fallback: cobrança criada externamente com externalReference "academy:${userId}:${courseSlug}"
  const parsedRef = parseAcademyReference(payload.payment.externalReference);
  if (!existing && parsedRef) {
    const { data: refCourse } = await supabaseAdmin
      .from("courses")
      .select("id")
      .eq("slug", parsedRef.courseSlug)
      .maybeSingle();

    if (refCourse?.id) {
      const { data: created, error: createError } = await supabaseAdmin
        .from("payments")
        .insert({
          user_id: parsedRef.userId,
          course_id: refCourse.id,
          plan_id: "course_purchase",
          provider: "asaas",
          provider_payment_id: payload.payment.id,
          status: newStatus,
          amount: Number(payload.payment.value ?? 0),
          billing_type: payload.payment.billingType ?? "PIX",
          invoice_url: payload.payment.invoiceUrl ?? null,
          due_date: payload.payment.dueDate ?? null,
          paid_at: paidAt ?? null,
          raw_payload: payload as unknown as Json,
        })
        .select("id, user_id, plan_id, course_id, status")
        .single();

      if (createError) throw createError;
      // Marca status anterior como pending para permitir liberação na primeira confirmação
      existing = { ...created, status: "pending" };
    }
  }

  if (!existing) return { ok: true, ignored: true };

  const wasPaid = PAID_STATUSES.has(existing.status ?? "");
  const isPaid = PAID_STATUSES.has(newStatus);

  const { error: updateError } = await supabaseAdmin
    .from("payments")
    .update({
      status: newStatus,
      amount: payload.payment.value,
      billing_type: payload.payment.billingType ?? "PIX",
      invoice_url: payload.payment.invoiceUrl ?? undefined,
      due_date: payload.payment.dueDate,
      paid_at: paidAt ?? undefined,
      raw_payload: payload as unknown as Json,
    })
    .eq("id", existing.id);
  if (updateError) throw updateError;

  // PAYMENT_CONFIRMED + PAYMENT_RECEIVED para a mesma cobrança não liberam em duplicidade,
  // porque depois do primeiro evento pago `wasPaid` passa a ser true.
  if (isPaid && !wasPaid) {
    const { data: course } = existing.course_id
      ? await supabaseAdmin
          .from("courses")
          .select("id, slug, title")
          .eq("id", existing.course_id)
          .maybeSingle()
      : { data: null };

    if (course?.slug === "google-ai-pro") {
      const { data: campaign } = await supabaseAdmin
        .from("bonus_campaigns")
        .select("id, bonus_type, bonus_target")
        .eq("slug", "google-ai-pro-10-first")
        .maybeSingle();

      if (!campaign) {
        return { ok: true, granted: false, status: newStatus, reason: "campaign_not_found" };
      }

      if (!campaign.id || !campaign.bonus_type || !campaign.bonus_target) {
        return { ok: true, granted: false, status: newStatus, reason: "campaign_invalid" };
      }

      const bonusResult = await supabaseAdmin.rpc("allocate_first_n_bonus", {
        _campaign_id: campaign.id,
        _user_id: existing.user_id,
        _payment_id: existing.id,
        _bonus_type: campaign.bonus_type,
        _course_id: campaign.bonus_target,
      });
      if (bonusResult.error) throw bonusResult.error;

      const bonus = bonusResult.data as {
        granted: boolean;
        position: number | null;
        campaign_id: string | null;
        course_id: string | null;
      } | null;
      if (bonus?.granted && bonus.course_id) {
        const { error: grantError } = await supabaseAdmin.rpc("grant_paid_access", {
          _user_id: existing.user_id,
          _plan_id: existing.plan_id,
          _course_id: bonus.course_id,
        });
        if (grantError) throw grantError;
      }
    } else {
      const { error: grantError } = await supabaseAdmin.rpc("grant_paid_access", {
        _user_id: existing.user_id,
        _plan_id: existing.plan_id,
        _course_id: existing.course_id ?? undefined,
      });
      if (grantError) throw grantError;
    }
  }

  return { ok: true, granted: isPaid && !wasPaid, status: newStatus };
}

function normalizeAsaasStatus(event: string, status: string | undefined) {
  const source = `${event} ${status ?? ""}`.toUpperCase();
  if (source.includes("CONFIRMED")) return "confirmed";
  if (source.includes("RECEIVED")) return "received";
  if (source.includes("OVERDUE")) return "overdue";
  if (source.includes("REFUND")) return "refunded";
  if (source.includes("CHARGEBACK")) return "chargeback";
  if (source.includes("DELETED") || source.includes("CANCEL")) return "cancelled";
  return "pending";
}

function getPaidAt(status: string, paymentDate?: string | null, confirmedDate?: string | null) {
  if (status !== "received" && status !== "confirmed") return null;
  return paymentDate ?? confirmedDate ?? new Date().toISOString();
}

export async function asaasFetch<T>(path: string, apiKey: string): Promise<T> {
  const headers = new Headers();
  headers.set("Accept", "application/json");
  headers.set("access_token", apiKey);
  headers.set("User-Agent", `FCIA-Academy/1.0 (+${getPublicSiteUrl()})`);

  const response = await fetch(`${ASAAS_API_BASE}${path}`, { method: "GET", headers });
  const text = await response.text();
  const body = text ? (JSON.parse(text) as unknown) : null;
  if (!response.ok) throw new Error("Não foi possível validar a cobrança no Asaas.");
  return body as T;
}
