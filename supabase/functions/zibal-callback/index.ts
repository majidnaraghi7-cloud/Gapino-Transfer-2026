import { createClient } from "npm:@supabase/supabase-js@2.116.0";

function secretKey(): string | null {
  const raw = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (raw) { try { const parsed = JSON.parse(raw) as Record<string, string>; if (typeof parsed.default === "string" && parsed.default.length > 20) return parsed.default; } catch { return null; } }
  const one = Deno.env.get("SUPABASE_SECRET_KEY"); if (one && one.length > 20) return one;
  const old = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"); return old && old.length > 20 ? old : null;
}
function html(title: string, message: string, status = 200) {
  const esc = (s: string) => s.replace(/[<>&"]/g, "");
  return new Response(`<!doctype html><html lang="fa" dir="rtl"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc(title)}</title><body style="font-family:sans-serif;background:#101012;color:#fff;padding:32px;line-height:1.9"><h2>${esc(title)}</h2><p>${esc(message)}</p><p>برای مشاهده وضعیت اشتراک یا کیف پول، به گپینو بازگردید و صفحه را به‌روزرسانی کنید.</p></body></html>`, { status, headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" } });
}
async function sha256(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest), b => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req: Request) => {
  if (req.method !== "GET") return html("درخواست نامعتبر", "روش درخواست پشتیبانی نمی‌شود.", 405);
  const supabaseUrl = Deno.env.get("SUPABASE_URL"), secret = secretKey(), merchant = Deno.env.get("ZIBAL_MERCHANT");
  if (!supabaseUrl || !secret || !merchant) return html("پرداخت در دسترس نیست", "تنظیمات امن درگاه هنوز کامل نشده است.", 503);
  const url = new URL(req.url), trackRaw = url.searchParams.get("trackId") ?? "";
  if (!/^\d{1,24}$/.test(trackRaw)) return html("پرداخت نامعتبر", "شناسه تراکنش معتبر نیست.", 400);
  const trackId = Number(trackRaw);
  if (!Number.isSafeInteger(trackId) || trackId <= 0) return html("پرداخت نامعتبر", "شناسه تراکنش معتبر نیست.", 400);

  const admin = createClient(supabaseUrl, secret, { auth: { autoRefreshToken: false, persistSession: false } });
  const { data: order, error: readError } = await admin.from("store_orders")
    .select("id,status,amount_irr,currency_code,payment_provider,provider_reference")
    .eq("payment_provider", "zibal").eq("provider_reference", trackRaw).maybeSingle();
  if (readError || !order || order.currency_code !== "IRR" || !Number.isSafeInteger(Number(order.amount_irr)) ||
      Number(order.amount_irr) <= 0 || !["pending", "paid"].includes(order.status))
    return html("سفارش پیدا نشد", "سفارش متناظر با این تراکنش پیدا نشد.", 404);
  if (order.status === "paid") return html("پرداخت قبلاً تأیید شده است", "این سفارش قبلاً با موفقیت در سرور ثبت شده است.");

  const verifyResponse = await fetch("https://gateway.zibal.ir/v1/verify", {
    method: "POST", headers: { "content-type": "application/json", "accept": "application/json" },
    body: JSON.stringify({ merchant, trackId }),
  });
  const verified = await verifyResponse.json().catch(() => null);
  const resultCode = Number(verified?.result);
  let confirmed = verified;
  if (resultCode === 201) {
    // A repeated verify can return "already verified". Reconcile with inquiry
    // before recording anything, so a failed first callback can be retried safely.
    const inquiryResponse = await fetch("https://gateway.zibal.ir/v1/inquiry", {
      method: "POST", headers: { "content-type": "application/json", "accept": "application/json" },
      body: JSON.stringify({ merchant, trackId }),
    });
    const inquiry = await inquiryResponse.json().catch(() => null);
    if (!inquiryResponse.ok || Number(inquiry?.status) !== 1) {
      return html("تأیید پرداخت انجام نشد", "زیبال وضعیت نهایی پرداخت را تأیید نکرده است؛ هیچ سکه یا اشتراکی فعال نشد.", 402);
    }
    confirmed = inquiry;
  } else if (!verifyResponse.ok || resultCode !== 100) {
    return html("تأیید پرداخت انجام نشد", "زیبال این تراکنش را به‌عنوان پرداخت موفق تأیید نکرده است.", 402);
  }

  const paidAmount = Number(confirmed?.amount);
  if (!Number.isSafeInteger(paidAmount) || paidAmount !== Number(order.amount_irr))
    return html("مغایرت مبلغ پرداخت", "مبلغ تأییدشده با مبلغ سفارش یکسان نیست؛ هیچ سکه یا اشتراکی فعال نشد.", 409);

  const refNumber = confirmed?.refNumber == null ? trackRaw : String(confirmed.refNumber);
  const stableHash = await sha256(`zibal|${trackRaw}|${paidAmount}|${refNumber}`);
  const { data: recorded, error: recordError } = await admin.rpc("record_verified_payment", {
    p_order_id: order.id, p_provider: "zibal", p_provider_reference: trackRaw,
    p_provider_event_id: refNumber, p_amount_irr: paidAmount, p_payload_sha256: stableHash,
  });
  if (recordError || !recorded || !["paid", "already_processed"].includes(String(recorded.status)))
    return html("ثبت پرداخت کامل نشد", "پرداخت از سمت زیبال بررسی شد، اما ثبت نهایی سفارش در گپینو کامل نشد. برای جلوگیری از ثبت ناقص، وضعیت را دوباره بررسی کنید.", 503);
  return html("پرداخت با موفقیت تأیید شد", "سفارش شما در سرور گپینو ثبت شد. اکنون به برنامه بازگردید.");
});
