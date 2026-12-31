type AuthSmsEvent = {
  user?: { phone?: unknown };
  sms?: { otp?: unknown };
};

const JSON_HEADERS = { "Content-Type": "application/json" };
const ASA_ENDPOINT = "https://api-payamak.com/api/v3/rest/sms/send";
const REQUEST_TIMEOUT_MS = 4_300;
const MAX_CLOCK_SKEW_SECONDS = 300;

function jsonError(status: number, error: string): Response {
  return new Response(JSON.stringify({ error }), {
    status,
    headers: JSON_HEADERS,
  });
}

function decodeBase64(value: string): Uint8Array {
  const binary = atob(value);
  return Uint8Array.from(binary, (char) => char.charCodeAt(0));
}

function encodeBase64(value: ArrayBuffer): string {
  return btoa(String.fromCharCode(...new Uint8Array(value)));
}

function constantTimeEqual(left: string, right: string): boolean {
  if (left.length !== right.length) return false;
  let difference = 0;
  for (let index = 0; index < left.length; index += 1) {
    difference |= left.charCodeAt(index) ^ right.charCodeAt(index);
  }
  return difference === 0;
}

async function verifyHookSignature(
  request: Request,
  rawBody: string,
  configuredSecret: string,
): Promise<boolean> {
  const id = request.headers.get("webhook-id");
  const timestamp = request.headers.get("webhook-timestamp");
  const signatures = request.headers.get("webhook-signature");

  if (!id || !timestamp || !signatures) return false;
  const timestampSeconds = Number(timestamp);
  if (!Number.isInteger(timestampSeconds)) return false;
  if (Math.abs(Date.now() / 1000 - timestampSeconds) > MAX_CLOCK_SKEW_SECONDS) {
    return false;
  }

  const secretText = configuredSecret.replace(/^v1,whsec_/, "");
  let secret: Uint8Array;
  try {
    secret = decodeBase64(secretText);
  } catch {
    return false;
  }
  if (secret.length === 0) return false;

  const key = await crypto.subtle.importKey(
    "raw",
    secret,
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signedContent = `${id}.${timestamp}.${rawBody}`;
  const digest = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(signedContent),
  );
  const expected = encodeBase64(digest);

  return signatures.split(" ").some((entry) => {
    const [version, signature] = entry.split(",", 2);
    return version === "v1" && !!signature &&
      constantTimeEqual(signature, expected);
  });
}

function normalizeIranianPhone(input: string): string | null {
  let phone = input.trim().replace(/[\s()-]/g, "");
  if (phone.startsWith("0098")) phone = `+${phone.slice(2)}`;
  if (phone.startsWith("09") && phone.length === 11) {
    phone = `+98${phone.slice(1)}`;
  } else if (phone.startsWith("9") && phone.length === 10) {
    phone = `+98${phone}`;
  } else if (phone.startsWith("98") && phone.length === 12) {
    phone = `+${phone}`;
  }
  return /^\+989\d{9}$/.test(phone) ? phone.replace(/^\+98/, "0") : null;
}

Deno.serve(async (request: Request): Promise<Response> => {
  if (request.method !== "POST") {
    return jsonError(405, "Method not allowed");
  }

  const hookSecret = Deno.env.get("SEND_SMS_HOOK_SECRET");
  const username = Deno.env.get("ASA_SMS_USERNAME");
  const password = Deno.env.get("ASA_SMS_PASSWORD");
  const sender = Deno.env.get("ASA_SMS_SENDER");

  if (!hookSecret || !username || !password || !sender) {
    // Do not log or return secret values. Keep the hook fail-closed.
    console.error("ASA SMS hook is missing required server configuration");
    return jsonError(503, "SMS provider is not configured");
  }

  const rawBody = await request.text();
  let signatureValid = false;
  try {
    signatureValid = await verifyHookSignature(request, rawBody, hookSecret);
  } catch {
    signatureValid = false;
  }
  if (!signatureValid) {
    return jsonError(401, "Invalid webhook signature");
  }

  let event: AuthSmsEvent;
  try {
    event = JSON.parse(rawBody) as AuthSmsEvent;
  } catch {
    return jsonError(400, "Invalid webhook payload");
  }

  const phoneInput = typeof event.user?.phone === "string"
    ? event.user.phone
    : "";
  const phone = normalizeIranianPhone(phoneInput);
  const otp = typeof event.sms?.otp === "string" ||
      typeof event.sms?.otp === "number"
    ? String(event.sms.otp)
    : "";

  if (!phone || !/^\d{4,10}$/.test(otp)) {
    return jsonError(400, "Missing or invalid phone number or OTP");
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);
  try {
    const response = await fetch(ASA_ENDPOINT, {
      method: "POST",
      headers: {
        "Username": username,
        "Password": password,
        "Content-Type": "application/json",
        "Accept": "application/json",
      },
      body: JSON.stringify({
        from: sender,
        recipients: [phone],
        message: `کد ورود گپینو: ${otp}`,
        type: 0,
      }),
      signal: controller.signal,
    });

    const responseText = await response.text();
    let providerResult: Record<string, unknown> = {};
    try {
      providerResult = JSON.parse(responseText) as Record<string, unknown>;
    } catch {
      // A non-JSON response is never treated as a successful send.
    }

    const returnBlock = providerResult.return as
      | Record<string, unknown>
      | undefined;
    const providerStatus = Number(
      returnBlock?.status ?? providerResult.status ?? 0,
    );

    if (!response.ok || providerStatus !== 200) {
      console.error("ASA SMS provider rejected the request", {
        httpStatus: response.status,
        providerStatus: Number.isFinite(providerStatus) ? providerStatus : 0,
      });
      return jsonError(502, "SMS provider rejected the request");
    }

    // ASA status 200 means accepted/queued, not confirmed handset delivery.
    return new Response("{}", { status: 200, headers: JSON_HEADERS });
  } catch (error) {
    const timedOut = error instanceof Error && error.name === "AbortError";
    console.error(timedOut ? "ASA SMS request timed out" : "ASA SMS request failed");
    return jsonError(502, "SMS provider request failed");
  } finally {
    clearTimeout(timeout);
  }
});
