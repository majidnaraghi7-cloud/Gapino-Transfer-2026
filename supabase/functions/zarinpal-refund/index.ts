import { createClient } from "npm:@supabase/supabase-js@2.116.0";

function secretKey(): string | null {
  const plural = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (plural) {
    try {
      const parsed = JSON.parse(plural) as Record<string, string>;
      if (typeof parsed.default === "string" && parsed.default.length > 20) return parsed.default;
    } catch { return null; }
  }
  const singular = Deno.env.get("SUPABASE_SECRET_KEY");
  if (singular && singular.length > 20) return singular;
  const legacy = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  return legacy && legacy.length > 20 ? legacy : null;
}

const GRAPHQL_URL = "https://next.zarinpal.com/api/v4/graphql/";

async function graphql(accessToken: string, query: string, variables: Record<string, unknown>) {
  const response = await fetch(GRAPHQL_URL, {
    method: "POST",
    headers: {
      "content-type": "application/json",
      accept: "application/json",
      authorization: `Bearer ${accessToken}`,
      "user-agent": "Gapino-Refund-Worker/1.0",
    },
    body: JSON.stringify({ query, variables }),
  });
  const result = await response.json().catch(() => null);
  if (!response.ok || result?.errors?.length) throw new Error("ZarinPal GraphQL request failed");
  return result?.data ?? {};
}

async function sha256(value: string) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest), b => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return Response.json({ error: "Method not allowed" }, { status: 405 });
  const internalSecret = Deno.env.get("GAPINO_REFUND_WORKER_SECRET") ?? "";
  if (!internalSecret || req.headers.get("x-gapino-worker-secret") !== internalSecret) {
    return Response.json({ error: "Forbidden" }, { status: 403 });
  }
  if (Deno.env.get("ZARINPAL_REFUNDS_ENABLED") !== "true") {
    return Response.json({ error: "Provider refunds are not enabled" }, { status: 503 });
  }
  const serviceUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = secretKey();
  const accessToken = Deno.env.get("ZARINPAL_ACCESS_TOKEN");
  const successStatuses = (Deno.env.get("ZARINPAL_REFUND_SUCCESS_STATUSES") ?? "")
    .split(",").map(s => s.trim().toUpperCase()).filter(Boolean);
  if (!serviceUrl || !serviceKey || !accessToken || successStatuses.length === 0) {
    return Response.json({ error: "Refund worker secrets/status mapping are incomplete" }, { status: 503 });
  }
  const admin = createClient(serviceUrl, serviceKey, { auth: { autoRefreshToken: false, persistSession: false } });
  const { data: requests, error: claimError } = await admin.rpc("claim_gapino_zarinpal_refunds", { p_limit: 10 });
  if (claimError) return Response.json({ error: "Unable to claim approved refund requests" }, { status: 500 });

  const outcomes: Array<{ request_id: string; status: string }> = [];
  for (const row of requests ?? []) {
    const requestId = String(row.request_id);
    const sessionId = typeof row.provider_session_id === "string" ? row.provider_session_id : "";
    const amount = Number(row.refund_amount_irr);
    const existingRefundId = typeof row.provider_refund_reference === "string"
      ? row.provider_refund_reference : "";
    if (!sessionId || !Number.isSafeInteger(amount) || amount <= 0) {
      outcomes.push({ request_id: requestId, status: "blocked_missing_verified_session_or_amount" });
      continue;
    }
    try {
      let refundId = existingRefundId;
      if (!refundId) {
        const createMutation = `
          mutation AddRefund(
            $session_id: ID!,
            $amount: BigInteger!,
            $description: String,
            $method: InstantPayoutActionTypeEnum,
            $reason: RefundReasonEnum
          ) {
            resource: AddRefund(
              session_id: $session_id,
              amount: $amount,
              description: $description,
              method: $method,
              reason: $reason
            ) {
              terminal_id
              id
              amount
              timeline { refund_amount refund_time refund_status }
            }
          }
        `;
        const created = await graphql(accessToken, createMutation, {
          session_id: sessionId,
          amount,
          description: `Gapino refund ${requestId}`,
          method: "PAYA",
          reason: "CUSTOMER_REQUEST",
        });
        refundId = String(created?.resource?.id ?? "");
        if (!refundId) throw new Error("ZarinPal did not return a refund ID");
        const timelineStatus = String(created?.resource?.timeline?.[0]?.refund_status ?? "REQUESTED").toUpperCase();
        const raw = JSON.stringify(created.resource);
        const { error: persistError } = await admin.rpc("record_gapino_refund_provider_result", {
          p_request_id: requestId,
          p_provider_refund_reference: refundId,
          p_provider_refund_status: timelineStatus,
          p_payload_sha256: await sha256(raw),
        });
        if (persistError) throw new Error("Refund was accepted but its provider reference could not be saved; reconcile manually");
      }

      const query = `
        query GetRefund($id: ID!) {
          refund: GetRefund(id: $id) { id amount status created_at description }
        }
      `;
      const retrieved = await graphql(accessToken, query, { id: refundId });
      const refundRecord = retrieved?.refund;
      const providerStatus = String(refundRecord?.status ?? "").toUpperCase();
      if (!refundRecord || !providerStatus) throw new Error("ZarinPal refund status is not available");
      const rawStatus = JSON.stringify(refundRecord);
      const { error: persistStatusError } = await admin.rpc("record_gapino_refund_provider_result", {
        p_request_id: requestId,
        p_provider_refund_reference: refundId,
        p_provider_refund_status: providerStatus,
        p_payload_sha256: await sha256(rawStatus),
      });
      if (persistStatusError) throw new Error("Unable to persist the provider refund status");

      if (successStatuses.includes(providerStatus)) {
        const { error: verifiedError } = await admin.rpc("record_verified_refund", {
          p_request_id: requestId,
          p_provider: "zarinpal",
          p_provider_refund_reference: refundId,
          p_provider_event_id: refundId,
          p_amount_irr: amount,
          p_payload_sha256: await sha256(rawStatus),
        });
        if (verifiedError) throw new Error("Provider refund is confirmed but ledger finalization failed");
        outcomes.push({ request_id: requestId, status: "completed" });
      } else {
        outcomes.push({ request_id: requestId, status: `provider_${providerStatus.toLowerCase() || "pending"}` });
      }
    } catch (error) {
      // Do not automatically retry an ambiguous provider timeout: a second AddRefund
      // could duplicate money movement. Keep the row for manual reconciliation.
      outcomes.push({
        request_id: requestId,
        status: error instanceof Error ? error.message : "provider_error",
      });
    }
  }
  return Response.json({ processed: outcomes.length, outcomes });
});
