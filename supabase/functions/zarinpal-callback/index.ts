import { createClient } from "npm:@supabase/supabase-js@2.116.0";

function secretKey(): string | null {
  const raw = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (raw) {
    try {
      const parsed = JSON.parse(raw) as Record<string, string>;
      if (typeof parsed.default === "string" && parsed.default.length > 20) return parsed.default;
    } catch { return null; }
  }
  const singular = Deno.env.get("SUPABASE_SECRET_KEY");
  if (singular && singular.length > 20) return singular;
  const legacy = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  return legacy && legacy.length > 20 ? legacy : null;
}

async function sha256(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest), b => b.toString(16).padStart(2, "0")).join("");
}

function html(title: string, message: string, status = 200) {
  const safe = (value: string) => value.replace(/[<>&"]/g, "");
  return new Response(`<!doctype html><html lang="fa" dir="rtl"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${safe(title)}</title><body style="font-family:sans-serif;background:#101012;color:#fff;padding:32px"><h2>${safe(title)}</h2><p>${safe(message)}</p><p>برای مشاهده وضعیت سفارش به گپینو بازگردید.</p></body></html>`, {
    status, headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method !== "GET") return html("درخواست نامعتبر", "روش درخواست پشتیبانی نمی‌شود.", 405);
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const secret = secretKey();
  const merchantId = Deno.env.get("ZARINPAL_MERCHANT_ID");
  const mode = (Deno.env.get("ZARINPAL_MODE") ?? "sandbox").toLowerCase();
  if (!supabaseUrl || !secret || !merchantId || !["sandbox", "production"].includes(mode)) {
    return html("پرداخت در دسترس نیست", "تنظیمات سمت سرور کامل نیست.", 503);
  }

  const url = new URL(req.url);
  const authority = url.searchParams.get("Authority") ?? "";
  const status = (url.searchParams.get("Status") ?? "").toUpperCase();
  if (!/^[A-Za-z0-9_-]{8,128}$/.test(authority)) return html("پرداخت نامعتبر", "شناسه بازگشت معتبر نیست.", 400);
  if (status !== "OK") return html("پرداخت انجام نشد", "درگاه پرداخت را موفق اعلام نکرده است.");

  const admin = createClient(supabaseUrl, secret, { auth: { autoRefreshToken: false, persistSession: false } });
  // Keep Authority in store_orders.provider_reference after fulfillment so
  // repeated callbacks can find the same order and be idempotently rechecked.
  const { data: order, error: readError } = await admin.from("store_orders")
    .select("id,status,amount_irr,currency_code,payment_provider,provider_reference,provider_session_id")
    .eq("payment_provider", "zarinpal").eq("provider_reference", authority).maybeSingle();

  if (readError || !order || order.currency_code !== "IRR" ||
      !Number.isSafeInteger(Number(order.amount_irr)) || Number(order.amount_irr) < 10000 ||
      !["pending", "paid"].includes(order.status)) {
    return html("سفارش پیدا نشد", "سفارش متناظر با این پرداخت پیدا نشد.", 404);
  }

  const apiBase = mode === "sandbox" ? "https://sandbox.zarinpal.com/pg/v4" : "https://payment.zarinpal.com/pg/v4";
  const verifyResponse = await fetch(`${apiBase}/payment/verify.json`, {
    method: "POST",
    headers: { "content-type": "application/json", "accept": "application/json" },
    body: JSON.stringify({ merchant_id: merchantId, amount: Number(order.amount_irr), authority }),
  });
  const verifyData = await verifyResponse.json().catch(() => null);
  const code = Number(verifyData?.data?.code);
  const refId = verifyData?.data?.ref_id;
  if (!verifyResponse.ok || ![100, 101].includes(code) ||
      (typeof refId !== "string" && typeof refId !== "number")) {
    return html("تأیید پرداخت ناموفق بود", "تراکنش از سمت زرین‌پال تأیید نشد.", 402);
  }

  const payloadHash = await sha256(url.searchParams.toString());
  const { data: recorded, error: recordError } = await admin.rpc("record_verified_payment", {
    p_order_id: order.id,
    p_provider: "zarinpal",
    // Authority is retained on the order for safe callback retries.
    // Zarinpal ref_id is stored as the provider event ID in the receipt ledger.
    p_provider_reference: authority,
    p_provider_event_id: String(refId),
    p_amount_irr: Number(order.amount_irr),
    p_payload_sha256: payloadHash,
  });
  if (recordError || !recorded || !["paid", "already_processed"].includes(String(recorded.status))) {
    return html("ثبت پرداخت کامل نشد", "وضعیت سفارش هنوز از پایگاه داده تأیید نشده است.", 503);
  }
  const providerSessionId = typeof verifyData?.data?.session_id === "string"
    ? verifyData.data.session_id
    : (typeof order.provider_session_id === "string" ? order.provider_session_id : null);
  if (providerSessionId && providerSessionId.length <= 256) {
    await admin.rpc("attach_gapino_provider_session", {
      p_order_id: order.id,
      p_session_id: providerSessionId,
    });
  }
  return html("پرداخت با موفقیت تأیید شد", "سفارش گپینو در سرور ثبت و پردازش شد.");
});
