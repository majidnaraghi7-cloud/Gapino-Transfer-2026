import { createClient } from "npm:@supabase/supabase-js@2.116.0";

const json = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });

function envKey(plural: string, singular: string, legacy: string): string | null {
  const raw = Deno.env.get(plural);
  if (raw) {
    try { const parsed = JSON.parse(raw) as Record<string, string>; if (typeof parsed.default === "string" && parsed.default.length > 20) return parsed.default; }
    catch { return null; }
  }
  const one = Deno.env.get(singular);
  if (one && one.length > 20) return one;
  const old = Deno.env.get(legacy);
  return old && old.length > 20 ? old : null;
}
function isUuid(value: unknown): value is string {
  return typeof value === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return json({ error: "Unauthorized" }, 401);
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const publishableKey = envKey("SUPABASE_PUBLISHABLE_KEYS", "SUPABASE_PUBLISHABLE_KEY", "SUPABASE_ANON_KEY");
  const secretKey = envKey("SUPABASE_SECRET_KEYS", "SUPABASE_SECRET_KEY", "SUPABASE_SERVICE_ROLE_KEY");
  const merchant = Deno.env.get("ZIBAL_MERCHANT");
  if (!supabaseUrl || !publishableKey || !secretKey || !merchant || merchant.trim().length < 3)
    return json({ error: "Zibal is not configured on the server yet" }, 503);

  let body: Record<string, unknown>;
  try {
    const raw = await req.text();
    if (raw.length > 4096) return json({ error: "Request too large" }, 413);
    const parsed: unknown = raw ? JSON.parse(raw) : {};
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return json({ error: "Invalid request body" }, 400);
    body = parsed as Record<string, unknown>;
  } catch { return json({ error: "Invalid JSON" }, 400); }

  if (!isUuid(body.idempotencyKey)) return json({ error: "A valid idempotencyKey is required" }, 400);
  if (!["gold_subscription", "coin_package", "advertisement_campaign"].includes(String(body.orderType)))
    return json({ error: "Unsupported order type" }, 400);

  const orderResponse = await fetch(`${supabaseUrl}/functions/v1/create-checkout-order`, {
    method: "POST",
    headers: { "content-type": "application/json", "apikey": publishableKey, "authorization": authorization },
    body: JSON.stringify({
      orderType: body.orderType, planKey: body.planKey, coinPackageId: body.coinPackageId,
      advertisementCampaignId: body.advertisementCampaignId, recipientId: body.recipientId,
      discountCode: body.discountCode, idempotencyKey: body.idempotencyKey,
    }),
  });
  const orderData = await orderResponse.json().catch(() => null);
  if (!orderResponse.ok || !orderData || !isUuid(orderData.order_id))
    return json({ error: orderData?.error ?? "Could not create checkout order" }, orderResponse.status || 400);

  const orderId = orderData.order_id as string;
  const amountIrr = Number(orderData.amount_irr);
  if (!Number.isSafeInteger(amountIrr) || amountIrr <= 0) return json({ error: "Invalid order amount" }, 409);

  const admin = createClient(supabaseUrl, secretKey, { auth: { autoRefreshToken: false, persistSession: false } });
  const { data: order, error: readError } = await admin.from("store_orders")
    .select("id,status,amount_irr,currency_code,payment_provider,provider_reference").eq("id", orderId).maybeSingle();
  if (readError || !order || order.status !== "pending" || Number(order.amount_irr) !== amountIrr || order.currency_code !== "IRR")
    return json({ error: "Order is not eligible for payment" }, 409);

  if (order.payment_provider === "zibal" && order.provider_reference && /^\d+$/.test(order.provider_reference))
    return json({ order_id: orderId, provider: "zibal", redirect_url: `https://gateway.zibal.ir/start/${order.provider_reference}`, payment_state: "pending" });
  if (order.payment_provider) return json({ error: "Order already belongs to another payment provider" }, 409);

  const callbackUrl = Deno.env.get("ZIBAL_CALLBACK_URL") ?? `${supabaseUrl}/functions/v1/zibal-callback`;
  if (!callbackUrl.startsWith("https://")) return json({ error: "Zibal callback URL must use HTTPS" }, 503);
  const providerResponse = await fetch("https://gateway.zibal.ir/v1/request", {
    method: "POST", headers: { "content-type": "application/json", "accept": "application/json" },
    body: JSON.stringify({ merchant, amount: amountIrr, callbackUrl, description: `Gapino order ${orderId}`, orderId }),
  });
  const providerData = await providerResponse.json().catch(() => null);
  const trackId = providerData?.trackId;
  if (!providerResponse.ok || Number(providerData?.result) !== 100 ||
      (!(typeof trackId === "number" && Number.isSafeInteger(trackId) && trackId > 0) &&
       !(typeof trackId === "string" && /^\d{1,24}$/.test(trackId))))
    return json({ error: providerData?.message ?? "Zibal did not create a payment session", provider_code: providerData?.result ?? null }, 502);

  const reference = String(trackId);
  const { data: saved, error: saveError } = await admin.from("store_orders")
    .update({ payment_provider: "zibal", provider_reference: reference })
    .eq("id", orderId).eq("status", "pending").is("provider_reference", null).select("id").maybeSingle();
  if (saveError || !saved) {
    const { data: current } = await admin.from("store_orders").select("payment_provider,provider_reference,status").eq("id", orderId).maybeSingle();
    if (current?.status === "pending" && current.payment_provider === "zibal" && current.provider_reference && /^\d+$/.test(current.provider_reference))
      return json({ order_id: orderId, provider: "zibal", redirect_url: `https://gateway.zibal.ir/start/${current.provider_reference}`, payment_state: "pending" });
    return json({ error: "Could not safely save Zibal payment session; retry with the same idempotency key" }, 503);
  }
  return json({ order_id: orderId, provider: "zibal", redirect_url: `https://gateway.zibal.ir/start/${reference}`, payment_state: "pending" });
});
