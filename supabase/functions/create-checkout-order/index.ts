import { createClient } from "npm:@supabase/supabase-js@2.116.0";

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store" },
  });
}

function isUuid(value: unknown): value is string {
  return typeof value === "string" &&
    /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$/.test(value);
}

function serviceKey(): string | null {
  const secretKeys = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (secretKeys) {
    try {
      const parsed = JSON.parse(secretKeys) as Record<string, string>;
      if (typeof parsed.default === "string" && parsed.default.length > 20) {
        return parsed.default;
      }
    } catch {
      return null;
    }
  }
  const legacy = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  return legacy && legacy.length > 20 ? legacy : null;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return json({ error: "Unauthorized" }, 401);

  let body: Record<string, unknown>;
  try {
    const raw = await req.text();
    if (raw.length > 4096) return json({ error: "Request too large" }, 413);
    const parsed: unknown = raw ? JSON.parse(raw) : {};
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
      return json({ error: "Invalid request body" }, 400);
    }
    body = parsed as Record<string, unknown>;
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }

  const orderType = body.orderType;
  const planKey = body.planKey;
  const coinPackageId = body.coinPackageId;
  const recipientId = body.recipientId;
  const discountCode = body.discountCode;
  const advertisementCampaignId = body.advertisementCampaignId;
  const idempotencyKey = body.idempotencyKey;

  if (!isUuid(idempotencyKey)) return json({ error: "A valid idempotencyKey is required" }, 400);
  if (recipientId !== undefined && recipientId !== null && !isUuid(recipientId)) {
    return json({ error: "Invalid recipientId" }, 400);
  }
  if (discountCode !== undefined && discountCode !== null &&
      (typeof discountCode !== "string" || discountCode.length > 64)) {
    return json({ error: "Invalid discountCode" }, 400);
  }

  if (orderType === "gold_subscription") {
    if (!["gold_monthly", "gold_yearly", "gold_lifetime"].includes(String(planKey)) ||
        coinPackageId !== undefined && coinPackageId !== null) {
      return json({ error: "Invalid Gold plan selection" }, 400);
    }
  } else if (orderType === "coin_package") {
    if (!isUuid(coinPackageId) || planKey !== undefined && planKey !== null) {
      return json({ error: "Invalid coin package selection" }, 400);
    }
  } else if (orderType === "advertisement_campaign") {
    if (!isUuid(advertisementCampaignId) ||
        planKey !== undefined && planKey !== null ||
        coinPackageId !== undefined && coinPackageId !== null ||
        discountCode !== undefined && discountCode !== null ||
        recipientId !== undefined && recipientId !== null) {
      return json({ error: "Invalid advertisement campaign selection" }, 400);
    }
  } else {
    return json({ error: "Unsupported order type" }, 400);
  }

  const url = Deno.env.get("SUPABASE_URL");
  let publishableKey: string | null = null;
  const publishableKeys = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  if (publishableKeys) {
    try {
      const parsed = JSON.parse(publishableKeys) as Record<string, string>;
      if (typeof parsed.default === "string" && parsed.default.length > 20) {
        publishableKey = parsed.default;
      }
    } catch {
      return json({ error: "Server publishable-key configuration is invalid" }, 503);
    }
  }
  publishableKey ??= Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ??
    Deno.env.get("SUPABASE_ANON_KEY");
  const key = serviceKey();
  if (!url || !publishableKey || !key) return json({ error: "Server configuration incomplete" }, 503);

  const caller = createClient(url, publishableKey, {
    global: { headers: { Authorization: authorization } },
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: authData, error: authError } = await caller.auth.getUser();
  if (authError || !authData.user) return json({ error: "Unauthorized" }, 401);

  const admin = createClient(url, key, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data, error } = await admin.rpc("create_checkout_order", {
    p_purchaser_id: authData.user.id,
    p_recipient_id: isUuid(recipientId) ? recipientId : authData.user.id,
    p_order_type: orderType,
    p_plan_key: orderType === "gold_subscription" ? planKey : null,
    p_coin_package_id: orderType === "coin_package" ? coinPackageId : null,
    p_discount_code: typeof discountCode === "string" ? discountCode.trim() : null,
    p_idempotency_key: idempotencyKey,
    p_advertisement_campaign_id: orderType === "advertisement_campaign" ? advertisementCampaignId : null,
  });
  if (error || !data || typeof data !== "object") {
    return json({ error: "Checkout order could not be created" }, 400);
  }

  return json({ ...data, payment_state: "awaiting_provider" });
});
