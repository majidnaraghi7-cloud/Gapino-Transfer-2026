import { createClient } from "npm:@supabase/supabase-js@2.116.0";

const json = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store" },
  });

function keyFromEnv(pluralName: string, singularName: string, legacyName: string): string | null {
  const plural = Deno.env.get(pluralName);
  if (plural) {
    try {
      const parsed = JSON.parse(plural) as Record<string, string>;
      if (typeof parsed.default === "string" && parsed.default.length > 20) return parsed.default;
    } catch { return null; }
  }
  const singular = Deno.env.get(singularName);
  if (singular && singular.length > 20) return singular;
  const legacy = Deno.env.get(legacyName);
  return legacy && legacy.length > 20 ? legacy : null;
}

function isUuid(value: unknown): value is string {
  return typeof value === "string" &&
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return json({ error: "Unauthorized" }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const publishableKey = keyFromEnv("SUPABASE_PUBLISHABLE_KEYS", "SUPABASE_PUBLISHABLE_KEY", "SUPABASE_ANON_KEY");
  const secretKey = keyFromEnv("SUPABASE_SECRET_KEYS", "SUPABASE_SECRET_KEY", "SUPABASE_SERVICE_ROLE_KEY");
  const merchantId = Deno.env.get("ZARINPAL_MERCHANT_ID");
  const callbackUrl = Deno.env.get("ZARINPAL_CALLBACK_URL");
  const mode = (Deno.env.get("ZARINPAL_MODE") ?? "sandbox").toLowerCase();

  if (!supabaseUrl || !publishableKey || !secretKey || !merchantId || !callbackUrl) {
    return json({ error: "Payment provider is not configured" }, 503);
  }
  if (mode !== "sandbox" && mode !== "production") return json({ error: "Invalid provider mode" }, 503);

  let body: Record<string, unknown>;
  try {
    const raw = await req.text();
    if (raw.length > 4096) return json({ error: "Request too large" }, 413);
    const parsed: unknown = raw ? JSON.parse(raw) : {};
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return json({ error: "Invalid request body" }, 400);
    body = parsed as Record<string, unknown>;
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }

  if (!isUuid(body.idempotencyKey)) return json({ error: "A valid idempotencyKey is required" }, 400);
  const provider = typeof body.provider === "string" ? body.provider : "zarinpal";
  if (provider !== "zarinpal") return json({ error: "Requested payment provider is not enabled" }, 400);

  // The existing checkout endpoint authenticates the user and calculates
  // product price/discount server-side. Never accept an amount from the app.
  const orderResponse = await fetch(`${supabaseUrl}/functions/v1/create-checkout-order`, {
    method: "POST",
    headers: { "content-type": "application/json", "apikey": publishableKey, "authorization": authorization },
    body: JSON.stringify({
      orderType: body.orderType,
      planKey: body.planKey,
      coinPackageId: body.coinPackageId,
      advertisementCampaignId: body.advertisementCampaignId,
      recipientId: body.recipientId,
      discountCode: body.discountCode,
      idempotencyKey: body.idempotencyKey,
    }),
  });
  const orderData = await orderResponse.json().catch(() => null);
  if (!orderResponse.ok || !orderData || !isUuid(orderData.order_id)) {
    return json({ error: "Could not create checkout order" }, orderResponse.status || 400);
  }

  const orderId = orderData.order_id as string;
  const amountIrr = Number(orderData.amount_irr);
  if (!Number.isSafeInteger(amountIrr) || amountIrr < 10000) {
    return json({ error: "Order amount is below the current Zarinpal minimum (10,000 IRR) or invalid" }, 409);
  }

  const admin = createClient(supabaseUrl, secretKey, { auth: { autoRefreshToken: false, persistSession: false } });
  const { data: order, error: readError } = await admin
    .from("store_orders")
    .select("id,status,amount_irr,currency_code,payment_provider,provider_reference,provider_session_id")
    .eq("id", orderId)
    .maybeSingle();

  if (readError || !order || order.status !== "pending" ||
      Number(order.amount_irr) !== amountIrr || order.currency_code !== "IRR") {
    return json({ error: "Order is not eligible for payment" }, 409);
  }

  const startPayBase = mode === "sandbox"
    ? "https://sandbox.zarinpal.com/pg/StartPay/"
    : "https://www.zarinpal.com/pg/StartPay/";

  if (order.payment_provider === "zarinpal" && order.provider_reference) {
    return json({
      order_id: orderId, provider: "zarinpal",
      redirect_url: `${startPayBase}${encodeURIComponent(order.provider_reference)}`,
      payment_state: "pending", mode,
    });
  }
  if (order.payment_provider && order.payment_provider !== "zarinpal") {
    return json({ error: "Order already belongs to another payment provider" }, 409);
  }

  // Zarinpal's v4 API amount is Rial; the order table is also IRR.
  const apiBase = mode === "sandbox"
    ? "https://sandbox.zarinpal.com/pg/v4"
    : "https://payment.zarinpal.com/pg/v4";

  const providerResponse = await fetch(`${apiBase}/payment/request.json`, {
    method: "POST",
    headers: { "content-type": "application/json", "accept": "application/json" },
    body: JSON.stringify({
      merchant_id: merchantId,
      amount: amountIrr,
      currency: "IRR",
      callback_url: callbackUrl,
      description: `Gapino order ${orderId}`,
      metadata: { order_id: orderId },
    }),
  });
  const providerData = await providerResponse.json().catch(() => null);
  const authority = providerData?.data?.authority;
  const providerSessionId = typeof providerData?.data?.session_id === "string" && providerData.data.session_id.length <= 256
    ? providerData.data.session_id : null;
  if (!providerResponse.ok || Number(providerData?.data?.code) !== 100 ||
      typeof authority !== "string" || authority.length < 8 || authority.length > 128) {
    return json({ error: "Zarinpal did not create a payment session" }, 502);
  }

  const { data: updated, error: updateError } = await admin
    .from("store_orders")
    .update({ payment_provider: "zarinpal", provider_reference: authority, provider_session_id: providerSessionId })
    .eq("id", orderId).eq("status", "pending")
    .is("provider_reference", null)
    .select("id").maybeSingle();

  if (updateError || !updated) {
    // A concurrent retry may have won the race. Reuse its saved authority.
    const { data: current } = await admin.from("store_orders")
      .select("payment_provider,provider_reference,provider_session_id,status").eq("id", orderId).maybeSingle();
    if (current?.status === "pending" && current.payment_provider === "zarinpal" && current.provider_reference) {
      return json({
        order_id: orderId, provider: "zarinpal",
        redirect_url: `${startPayBase}${encodeURIComponent(current.provider_reference)}`,
        payment_state: "pending", mode,
      });
    }
    return json({ error: "Could not persist payment session; retry with the same idempotency key" }, 503);
  }

  return json({
    order_id: orderId, provider: "zarinpal",
    redirect_url: `${startPayBase}${encodeURIComponent(authority)}`,
    payment_state: "pending", mode,
  });
});
