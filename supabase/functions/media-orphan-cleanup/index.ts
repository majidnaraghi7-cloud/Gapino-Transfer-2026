import { createClient } from "npm:@supabase/supabase-js@2.116.0";

type BucketName = "avatars" | "chat-attachments";
type Candidate = {
  bucket: BucketName;
  path: string;
  createdAt: Date;
};

const PAGE_SIZE = 100;
const MAX_SCANNED_OBJECTS = 20_000;
const DEFAULT_MAX_DELETES = 50;
const RETENTION_DAYS = 30;

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store" },
  });
}

function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function isValidObjectPath(bucket: BucketName, path: string): boolean {
  const uuid = "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}";
  if (bucket === "avatars") {
    return new RegExp(`^${uuid}/avatar_[0-9]+\\.(jpg|png|webp)$`).test(path);
  }
  return new RegExp(`^${uuid}/${uuid}/[0-9]+\\.(jpg|png|webp)$`).test(path);
}

function getServiceKey(): string | null {
  const raw = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (raw) {
    try {
      const parsed = JSON.parse(raw) as Record<string, string>;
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

async function listBucket(
  admin: ReturnType<typeof createClient>,
  bucket: BucketName,
  cutoff: Date,
): Promise<{ candidates: Candidate[]; scanned: number; truncated: boolean }> {
  const candidates: Candidate[] = [];
  const folders = [""];
  const visited = new Set<string>();
  let scanned = 0;
  let truncated = false;

  while (folders.length > 0) {
    const folder = folders.shift()!;
    if (visited.has(folder)) continue;
    visited.add(folder);

    let offset = 0;
    while (true) {
      const { data, error } = await admin.storage.from(bucket).list(folder, {
        limit: PAGE_SIZE,
        offset,
        sortBy: { column: "name", order: "asc" },
      });
      if (error) throw new Error(`Storage listing failed for ${bucket}`);

      const items = data ?? [];
      for (const item of items) {
        scanned++;
        if (scanned > MAX_SCANNED_OBJECTS) {
          truncated = true;
          return { candidates, scanned: MAX_SCANNED_OBJECTS, truncated };
        }

        const path = folder ? `${folder}/${item.name}` : item.name;
        if (item.id == null) {
          folders.push(path);
          continue;
        }
        if (!isValidObjectPath(bucket, path)) continue;

        const timestamp = item.created_at ?? item.updated_at;
        if (!timestamp) continue;
        const createdAt = new Date(timestamp);
        if (!Number.isFinite(createdAt.getTime()) || createdAt >= cutoff) continue;

        candidates.push({ bucket, path, createdAt });
      }

      if (items.length < PAGE_SIZE) break;
      offset += PAGE_SIZE;
    }
  }

  return { candidates, scanned, truncated };
}

async function isReferenced(
  admin: ReturnType<typeof createClient>,
  candidate: Candidate,
): Promise<boolean> {
  const table = candidate.bucket === "avatars" ? "profiles" : "messages";
  const column = candidate.bucket === "avatars" ? "avatar_path" : "media_path";
  const { data, error } = await admin.from(table).select("id")
    .eq(column, candidate.path).limit(1);
  if (error) throw new Error("Reference check failed");
  return (data?.length ?? 0) > 0;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const configuredSecret = Deno.env.get("MEDIA_CLEANUP_SECRET") ?? "";
  const suppliedSecret = req.headers.get("x-media-cleanup-secret") ?? "";
  if (configuredSecret.length < 32 ||
      !constantTimeEqual(configuredSecret, suppliedSecret)) {
    return json({ error: "Unauthorized" }, 401);
  }

  let body: { dryRun?: boolean; maxDeletes?: number };
  try {
    const raw = await req.text();
    if (raw.length > 4096) return json({ error: "Request too large" }, 413);
    const parsed: unknown = raw ? JSON.parse(raw) : {};
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
      return json({ error: "Invalid request body" }, 400);
    }
    body = parsed as { dryRun?: boolean; maxDeletes?: number };
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }

  const dryRun = body.dryRun !== false;
  const requestedLimit = Number.isInteger(body.maxDeletes) ? body.maxDeletes! : DEFAULT_MAX_DELETES;
  const maxDeletes = Math.max(1, Math.min(requestedLimit, DEFAULT_MAX_DELETES));
  const avatarDeleteEnabled = Deno.env.get("MEDIA_CLEANUP_AVATAR_DELETE_ENABLED") === "true";
  const chatDeleteEnabled = Deno.env.get("MEDIA_CLEANUP_CHAT_DELETE_ENABLED") === "true";

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = getServiceKey();
  if (!supabaseUrl || !serviceKey) {
    return json({ error: "Server configuration incomplete" }, 503);
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  try {
    const cutoff = new Date(Date.now() - RETENTION_DAYS * 24 * 60 * 60 * 1000);
    const avatarScan = await listBucket(admin, "avatars", cutoff);
    const chatScan = await listBucket(admin, "chat-attachments", cutoff);
    const candidates = [...avatarScan.candidates, ...chatScan.candidates]
      .sort((a, b) => a.createdAt.getTime() - b.createdAt.getTime());

    let referenced = 0;
    let eligible = 0;
    let deleted = 0;
    let failed = 0;
    let claimed = 0;
    let deleteAttempts = 0;

    for (const candidate of candidates) {
      if (deleteAttempts >= maxDeletes) break;
      let inUse: boolean;
      try {
        inUse = await isReferenced(admin, candidate);
      } catch {
        failed++;
        continue;
      }
      if (inUse) {
        referenced++;
        continue;
      }
      eligible++;

      const bucketEnabled = candidate.bucket === "avatars"
        ? avatarDeleteEnabled
        : chatDeleteEnabled;
      if (dryRun || !bucketEnabled) continue;
      deleteAttempts++;

      // This RPC takes a transaction-scoped advisory lock shared with the
      // profile/message RLS checks, then creates a durable tombstone only if
      // the object is still old and unreferenced. It fails closed if absent.
      const { data: canDelete, error: claimError } = await admin.rpc(
        "claim_media_cleanup_path",
        {
          p_bucket: candidate.bucket,
          p_object_path: candidate.path,
          p_older_than: cutoff.toISOString(),
        },
      );
      if (claimError || canDelete !== true) {
        failed++;
        continue;
      }
      claimed++;

      const { error: removeError } = await admin.storage
        .from(candidate.bucket).remove([candidate.path]);
      if (removeError) {
        // Keep the durable claim. The next scheduled run can retry deletion,
        // while client writes remain unable to re-reference this object.
        failed++;
        continue;
      }
      deleted++;
    }

    return json({
      ok: true,
      dryRun,
      retentionDays: RETENTION_DAYS,
      maxDeletes,
      scanned: {
        avatars: avatarScan.scanned,
        chatAttachments: chatScan.scanned,
      },
      truncated: {
        avatars: avatarScan.truncated,
        chatAttachments: chatScan.truncated,
      },
      candidates: candidates.length,
      referenced,
      eligible,
      claimsCreatedOrReused: claimed,
      deleteAttempts,
      deleted,
      failed,
      deletionEnabled: {
        avatars: avatarDeleteEnabled,
        chatAttachments: chatDeleteEnabled,
      },
    });
  } catch {
    return json({ error: "Cleanup scan failed; no further deletion attempted" }, 503);
  }
});
