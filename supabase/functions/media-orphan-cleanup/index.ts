import { createClient } from "npm:@supabase/supabase-js@2.116.0";

type BucketName = "avatars" | "chat-attachments" | "post-media" | "story-media";
type Candidate = {
  bucket: BucketName;
  path: string;
  createdAt: Date;
};

const BUCKETS: BucketName[] = [
  "avatars",
  "chat-attachments",
  "post-media",
  "story-media",
];
const PAGE_SIZE = 100;
const MAX_SCANNED_OBJECTS_PER_BUCKET = 20_000;
const DEFAULT_MAX_DELETES = 50;
const RETENTION_DAYS = 30;

const REFERENCES: Record<BucketName, Array<[string, string]>> = {
  avatars: [
    ["profiles", "avatar_path"],
    ["channels", "avatar_path"],
    ["groups", "avatar_path"],
    ["pages", "avatar_path"],
  ],
  "chat-attachments": [["messages", "media_path"]],
  "post-media": [
    ["channel_posts", "media_path"],
    ["posts", "media_path"],
  ],
  "story-media": [["stories", "media_path"]],
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store" },
  });
}

function isUuid(value: string): boolean {
  return /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$/.test(value);
}

function isValidObjectPath(bucket: BucketName, path: string): boolean {
  const segments = path.split("/");
  if (segments.some((part) => !part || part === "." || part === "..")) return false;

  if (bucket === "avatars") {
    return segments.length === 2 &&
      isUuid(segments[0]) &&
      /^[A-Za-z0-9_-][A-Za-z0-9._-]*\.(jpg|jpeg|png|webp)$/i.test(segments[1]);
  }
  if (bucket === "chat-attachments") {
    return segments.length === 3 &&
      isUuid(segments[0]) &&
      isUuid(segments[1]) &&
      /^[0-9]+\.(jpg|png|webp)$/i.test(segments[2]);
  }

  // Post/story paths are owner-prefixed and may contain nested media folders.
  // Keep the accepted character set narrow; only image/video formats in the
  // live bucket allowlist are considered for cleanup.
  return segments.length >= 2 &&
    isUuid(segments[0]) &&
    segments.slice(1).every((part) => /^[A-Za-z0-9_-][A-Za-z0-9._-]*$/.test(part)) &&
    /\.(jpg|jpeg|png|webp|mp4)$/i.test(segments[segments.length - 1]);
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
        if (scanned > MAX_SCANNED_OBJECTS_PER_BUCKET) {
          return {
            candidates,
            scanned: MAX_SCANNED_OBJECTS_PER_BUCKET,
            truncated: true,
          };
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

  return { candidates, scanned, truncated: false };
}

async function isReferenced(
  admin: ReturnType<typeof createClient>,
  candidate: Candidate,
): Promise<boolean> {
  for (const [table, column] of REFERENCES[candidate.bucket]) {
    const { data, error } = await admin.from(table).select("id")
      .eq(column, candidate.path).limit(1);
    if (error) throw new Error(`Reference check failed for ${table}`);
    if ((data?.length ?? 0) > 0) return true;
  }
  return false;
}

function deletionEnabled(bucket: BucketName): boolean {
  const flagByBucket: Record<BucketName, string> = {
    avatars: "MEDIA_CLEANUP_AVATAR_DELETE_ENABLED",
    "chat-attachments": "MEDIA_CLEANUP_CHAT_DELETE_ENABLED",
    "post-media": "MEDIA_CLEANUP_POST_DELETE_ENABLED",
    "story-media": "MEDIA_CLEANUP_STORY_DELETE_ENABLED",
  };
  return Deno.env.get(flagByBucket[bucket]) === "true";
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) {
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
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = getServiceKey();
  const publicKey = Deno.env.get("SUPABASE_ANON_KEY") ??
    Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
  if (!supabaseUrl || !serviceKey || !publicKey) {
    return json({ error: "Server configuration incomplete" }, 503);
  }

  const caller = createClient(supabaseUrl, publicKey, {
    global: { headers: { Authorization: authorization } },
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: userData, error: userError } = await caller.auth.getUser();
  if (userError || !userData.user) {
    return json({ error: "Unauthorized" }, 401);
  }
  const { data: canCleanup, error: accessError } =
    await caller.rpc("can_run_media_cleanup");
  if (accessError || canCleanup !== true) {
    return json({ error: "Owner access required" }, 403);
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  try {
    const cutoff = new Date(Date.now() - RETENTION_DAYS * 24 * 60 * 60 * 1000);
    const scans = {} as Record<BucketName, { candidates: Candidate[]; scanned: number; truncated: boolean }>;
    for (const bucket of BUCKETS) {
      scans[bucket] = await listBucket(admin, bucket, cutoff);
    }

    const candidates = BUCKETS.flatMap((bucket) => scans[bucket].candidates)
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

      if (dryRun || !deletionEnabled(candidate.bucket)) continue;
      deleteAttempts++;

      // This RPC takes a transaction-scoped advisory lock shared with every
      // table policy that can reference this bucket, then creates a durable
      // tombstone only if the object is still old and unreferenced.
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
        // Keep the durable claim so later runs can retry without allowing
        // another table to re-reference the object.
        failed++;
        continue;
      }
      deleted++;
    }

    const scanned = {} as Record<BucketName, number>;
    const truncated = {} as Record<BucketName, boolean>;
    const deletionFlags = {} as Record<BucketName, boolean>;
    for (const bucket of BUCKETS) {
      scanned[bucket] = scans[bucket].scanned;
      truncated[bucket] = scans[bucket].truncated;
      deletionFlags[bucket] = deletionEnabled(bucket);
    }

    return json({
      ok: true,
      dryRun,
      retentionDays: RETENTION_DAYS,
      maxDeletes,
      scanned,
      truncated,
      candidates: candidates.length,
      referenced,
      eligible,
      claimsCreatedOrReused: claimed,
      deleteAttempts,
      deleted,
      failed,
      deletionEnabled: deletionFlags,
    });
  } catch {
    return json({ error: "Cleanup scan failed; no further deletion attempted" }, 503);
  }
});
