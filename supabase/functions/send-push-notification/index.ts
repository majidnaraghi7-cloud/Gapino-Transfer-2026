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

const cors = {
  "access-control-allow-origin": "*",
  "access-control-allow-headers": "authorization, x-client-info, apikey, content-type, x-gapino-internal-secret",
  "access-control-allow-methods": "POST, OPTIONS",
};

async function b64url(bytes: Uint8Array): Promise<string> {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}
function encodeJson(value: unknown): string {
  const raw = new TextEncoder().encode(JSON.stringify(value));
  let binary = "";
  for (const byte of raw) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}
async function googleAccessToken(serviceAccount: Record<string, string>): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const unsigned = encodeJson({ alg: "RS256", typ: "JWT" }) + "." + encodeJson({
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: serviceAccount.token_uri || "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  });
  const pem = serviceAccount.private_key.replace(/\\n/g, "\n");
  const der = Uint8Array.from(
    atob(pem.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "")),
    c => c.charCodeAt(0),
  );
  const key = await crypto.subtle.importKey(
    "pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned),
  ));
  const assertion = unsigned + "." + await b64url(signature);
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
  const serviceKey = secretKey();
  const projectId = Deno.env.get("FIREBASE_PROJECT_ID");
  const accountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
  if (!serviceUrl || !serviceKey || !projectId || !accountJson) {
    return Response.json({ error: "Push provider is not configured" }, { status: 503, headers: cors });
  }
  let body: Record<string, unknown>;
  try { body = await req.json(); } catch {
    return Response.json({ error: "Invalid JSON" }, { status: 400, headers: cors });
  }
  if (body.mode !== "drain") {
    return Response.json({ error: "Only server-side queue draining is supported" }, { status: 400, headers: cors });
  }

  const admin = createClient(serviceUrl, serviceKey, { auth: { autoRefreshToken: false, persistSession: false } });
  let account: Record<string, string>;
  try { account = JSON.parse(accountJson); } catch {
    return Response.json({ error: "Firebase service account JSON is invalid" }, { status: 503, headers: cors });
  }
  let accessToken: string;
  try { accessToken = await googleAccessToken(account); } catch {
    return Response.json({ error: "Unable to authorize with Firebase" }, { status: 502, headers: cors });
  }
  const { data: deliveries, error: claimError } = await admin.rpc(
    "claim_gapino_push_deliveries", { p_limit: 50 },
  );
  if (claimError) return Response.json({ error: "Unable to claim push deliveries" }, { status: 500, headers: cors });

  let delivered = 0;
  let retried = 0;
  let noDevices = 0;
  for (const item of deliveries ?? []) {
    const deliveryId = String(item.delivery_id);
    const userId = String(item.user_id);
    const { data: devices, error: tokenError } = await admin.from("device_push_tokens")
      .select("id, token").eq("user_id", userId).is("disabled_at", null).limit(100);
    if (tokenError) {
      await admin.rpc("finish_gapino_push_delivery", {
        p_delivery_id: deliveryId, p_success: false, p_error: "Token lookup failed",
      });
      retried++;
      continue;
    }
    if (!devices?.length) {
      await admin.rpc("finish_gapino_push_delivery", {
        p_delivery_id: deliveryId, p_success: true, p_error: null,
      });
      noDevices++;
      continue;
    }

    let sent = 0;
    let transientFailure = false;
    for (const device of devices) {
      const data = {
        notification_id: String(item.notification_id ?? deliveryId),
        target_type: String(item.target_type ?? ""),
        target_id: String(item.target_id ?? ""),
      };
      const response = await fetch(
        `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(projectId)}/messages:send`,
        {
          method: "POST",
          headers: { authorization: `Bearer ${accessToken}`, "content-type": "application/json" },
          body: JSON.stringify({
            message: {
              token: device.token,
              notification: { title: String(item.title ?? "گپینو"), body: String(item.body ?? "") },
              data,
              android: { priority: "HIGH", notification: { channel_id: "gapino_urgent", sound: "default" } },
            },
          }),
        },
      );
      const result = await response.json().catch(() => ({}));
      if (response.ok && typeof result.name === "string") {
        sent++;
      } else if (String(result?.error?.details?.[0]?.errorCode ?? "") === "UNREGISTERED") {
        await admin.from("device_push_tokens")
          .update({ disabled_at: new Date().toISOString() }).eq("id", device.id);
      } else {
        transientFailure = true;
      }
    }
    const success = sent > 0 || !transientFailure;
    await admin.rpc("finish_gapino_push_delivery", {
      p_delivery_id: deliveryId,
      p_success: success,
      p_error: success ? null : "All device delivery attempts failed",
    });
    if (success) delivered++; else retried++;
  }
  return Response.json({ claimed: deliveries?.length ?? 0, delivered, retried, no_devices: noDevices }, { headers: cors });
});
