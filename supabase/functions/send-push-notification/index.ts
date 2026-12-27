import { createClient } from "npm:@supabase/supabase-js@2.116.0";

const cors = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "authorization, x-client-info, apikey, content-type, x-gapino-internal-secret",
  "access-control-allow-methods": "POST, OPTIONS",
};

function b64url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}
function encodeJson(value: unknown): string {
  return b64url(new TextEncoder().encode(JSON.stringify(value)));
}
async function googleAccessToken(serviceAccount: Record<string, string>): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = encodeJson({ alg: "RS256", typ: "JWT" });
  const claim = encodeJson({
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: serviceAccount.token_uri || "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  });
  const unsigned = header + "." + claim;
  const pem = serviceAccount.private_key.replace(/\\n/g, "\n");
  const der = Uint8Array.from(atob(pem.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "")), c => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned),
  ));
  const assertion = unsigned + "." + b64url(signature);
  const tokenResponse = await fetch(serviceAccount.token_uri || "https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const payload = await tokenResponse.json().catch(() => ({}));
  if (!tokenResponse.ok || typeof payload.access_token !== "string") {
    throw new Error("Google OAuth token exchange failed");
  }
  return payload.access_token;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return Response.json({ error: "Method not allowed" }, { status: 405, headers: cors });
  const internalSecret = Deno.env.get("GAPINO_PUSH_INTERNAL_SECRET") ?? "";
  if (!internalSecret || req.headers.get("x-gapino-internal-secret") !== internalSecret) {
    return Response.json({ error: "Forbidden" }, { status: 403, headers: cors });
  }
  const serviceUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const projectId = Deno.env.get("FIREBASE_PROJECT_ID");
  const serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
  if (!serviceUrl || !serviceKey || !projectId || !serviceAccountJson) {
    return Response.json({ error: "Push provider is not configured" }, { status: 503, headers: cors });
  }
  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return Response.json({ error: "Invalid JSON" }, { status: 400, headers: cors }); }
  const userIds = Array.isArray(body.user_ids) ? [...new Set(body.user_ids.filter((v): v is string => typeof v === "string" && /^[0-9a-f-]{36}$/i.test(v)))] : [];
  const title = typeof body.title === "string" ? body.title.trim().slice(0, 120) : "";
  const messageBody = typeof body.body === "string" ? body.body.trim().slice(0, 1000) : "";
  const data = body.data && typeof body.data === "object" && !Array.isArray(body.data)
    ? Object.fromEntries(Object.entries(body.data as Record<string, unknown>).filter(([,v]) => typeof v === "string").slice(0,20))
    : {};
  if (!userIds.length || userIds.length > 100 || !title || !messageBody) {
    return Response.json({ error: "user_ids (1..100), title and body are required" }, { status: 400, headers: cors });
  }

  const admin = createClient(serviceUrl, serviceKey, { auth: { autoRefreshToken: false, persistSession: false } });
  const { data: devices, error } = await admin.from("device_push_tokens")
    .select("id, user_id, token").in("user_id", userIds).is("disabled_at", null).limit(1000);
  if (error) return Response.json({ error: "Unable to load device tokens" }, { status: 500, headers: cors });
  const tokens = devices ?? [];
  if (!tokens.length) return Response.json({ sent: 0, invalid: 0, skipped: 0 }, { headers: cors });

  let account: Record<string, string>;
  try { account = JSON.parse(serviceAccountJson); } catch {
    return Response.json({ error: "Firebase service account JSON is invalid" }, { status: 503, headers: cors });
  }
  let accessToken: string;
  try { accessToken = await googleAccessToken(account); } catch {
    return Response.json({ error: "Unable to authorize with Firebase" }, { status: 502, headers: cors });
  }

  let sent = 0;
  let invalid = 0;
  for (const device of tokens) {
    const response = await fetch(`https://fcm.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/messages:send`, {
      method: "POST",
      headers: { authorization: `Bearer ${accessToken}`, "content-type": "application/json" },
      body: JSON.stringify({
        message: {
          token: device.token,
          notification: { title, body: messageBody },
          data,
          android: { priority: "HIGH", notification: { channel_id: "gapino_urgent", sound: "default" } },
        },
      }),
    });
    const result = await response.json().catch(() => ({}));
    if (response.ok && typeof result.name === "string") sent++;
    else if (String(result?.error?.details?.[0]?.errorCode ?? "") === "UNREGISTERED") {
      invalid++;
      await admin.from("device_push_tokens").update({ disabled_at: new Date().toISOString() }).eq("id", device.id);
    }
  }
  return Response.json({ sent, invalid, attempted: tokens.length }, { headers: cors });
});
