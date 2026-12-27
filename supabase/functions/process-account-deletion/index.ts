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

const buckets = ["avatars", "chat-attachments", "post-media", "story-media"];

async function listUserObjects(admin: ReturnType<typeof createClient>, bucket: string, prefix: string): Promise<string[]> {
  const found: string[] = [];
  let offset = 0;
  while (true) {
    const { data, error } = await admin.storage.from(bucket).list(prefix, { limit: 100, offset });
    if (error) throw new Error(`Storage listing failed for ${bucket}`);
    const rows = data ?? [];
    for (const item of rows) {
      const path = `${prefix}/${item.name}`;
      if (item.id === null) found.push(...await listUserObjects(admin, bucket, path));
      else found.push(path);
    }
    if (rows.length < 100) break;
    offset += rows.length;
  }
  return found;
}

async function removeUserObjects(admin: ReturnType<typeof createClient>, bucket: string, userId: string) {
  const paths = await listUserObjects(admin, bucket, userId);
  for (let i = 0; i < paths.length; i += 100) {
    const { error } = await admin.storage.from(bucket).remove(paths.slice(i, i + 100));
    if (error) throw new Error(`Storage cleanup failed for ${bucket}`);
  }
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return Response.json({ error: "Method not allowed" }, { status: 405 });
  const expectedSecret = Deno.env.get("GAPINO_DELETION_WORKER_SECRET") ?? "";
  if (!expectedSecret || req.headers.get("x-gapino-worker-secret") !== expectedSecret) {
    return Response.json({ error: "Forbidden" }, { status: 403 });
  }
  const url = Deno.env.get("SUPABASE_URL");
  const key = secretKey();
  if (!url || !key) return Response.json({ error: "Server is not configured" }, { status: 503 });
  const admin = createClient(url, key, { auth: { autoRefreshToken: false, persistSession: false } });
  const { data: due, error: claimError } = await admin.rpc("claim_gapino_account_deletions", { p_limit: 10 });
  if (claimError) return Response.json({ error: "Unable to claim deletion requests" }, { status: 500 });

  const outcomes: Array<{ request_id: string; status: string }> = [];
  for (const row of due ?? []) {
    const requestId = String(row.request_id);
    const userId = String(row.user_id);
    try {
      const { data: authRecord, error: authLookupError } = await admin.auth.admin.getUserById(userId);
      if (authLookupError && !/not found|does not exist/i.test(authLookupError.message)) {
        throw new Error("Unable to verify the account before deletion");
      }
      if (authRecord?.user) {
        const { error: deleteError } = await admin.auth.admin.deleteUser(userId);
        if (deleteError) throw new Error("Auth account deletion was rejected");
      }
      // Auth deletion removes relational data according to declared FK actions.
      // Private media is removed separately; a failure is recorded for manual cleanup.
      for (const bucket of buckets) await removeUserObjects(admin, bucket, userId);
      const { error: finishError } = await admin.rpc("finish_gapino_account_deletion", {
        p_request_id: requestId, p_success: true, p_failure_reason: null,
      });
      if (finishError) throw new Error("Deletion completion could not be recorded");
      outcomes.push({ request_id: requestId, status: "completed" });
    } catch (error) {
      await admin.rpc("finish_gapino_account_deletion", {
        p_request_id: requestId,
        p_success: false,
        p_failure_reason: error instanceof Error ? error.message : "Unknown deletion error",
      });
      outcomes.push({ request_id: requestId, status: "failed" });
    }
  }
  return Response.json({ processed: outcomes.length, outcomes });
});
