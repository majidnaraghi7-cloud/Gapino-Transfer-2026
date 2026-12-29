const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  const authorization = req.headers.get("Authorization");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const apiKey =
    Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ??
    Deno.env.get("SUPABASE_ANON_KEY");

  if (!authorization?.startsWith("Bearer ") || !supabaseUrl || !apiKey) {
    return json({ error: "Authentication required" }, 401);
  }

  try {
    const response = await fetch(
      `${supabaseUrl}/rest/v1/rpc/bind_gapino_owner_once`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "apikey": apiKey,
          "Authorization": authorization,
        },
        body: "{}",
      },
    );

    if (!response.ok) {
      return json({ error: "Owner binding could not be completed" }, 403);
    }

    const bound = await response.json();
    if (bound !== true) {
      return json({ error: "This verified account is not eligible for owner binding" }, 403);
    }

    return json({ ok: true, ownerBound: true });
  } catch {
    return json({ error: "Temporary owner binding failure" }, 503);
  }
});
