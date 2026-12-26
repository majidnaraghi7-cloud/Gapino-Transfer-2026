# Gapino secure media lifecycle contract

Status: design-only. No bucket, table, endpoint, storage policy, or upload feature is created by this document.

## Goals
- Support private conversation attachments and explicitly public room media without exposing private files through guessable URLs.
- Make ownership and authorization decisions on the server for every upload, read, delete, and download.
- Keep attachments disabled until the complete lifecycle is deployed and reviewed.

## Required lifecycle
1. Client requests an upload intent for a specific destination (conversation or room), media category, declared MIME type, byte length, and client idempotency key.
2. Server authenticates the account, validates destination access, applies per-account and per-destination quotas, and creates a short-lived pending intent bound to the owner and destination.
3. Server issues a short-lived, single-purpose upload authorization to a private quarantine location. The client never chooses an object key or final public URL.
4. Upload completion is verified server-side against actual object size, detected MIME/signature, checksum, intent state, and ownership. Client-supplied metadata is not trusted.
5. Quarantine scanning and moderation determine whether the object is accepted, rejected, or requires review. Rejected objects are inaccessible and scheduled for deletion.
6. Only accepted objects can be attached to a message through a server-side attachment reference. The message and attachment must share the same authorized destination.
7. Every download request re-checks current conversation membership or room visibility and applicable personal-block rules before issuing a short-lived signed URL or proxying bytes.
8. Deletion, account closure, message deletion, expiry, and moderation actions revoke access and enqueue object deletion. Reconciliation removes orphaned uploads and expired intents.

## Security requirements
- Private-by-default object storage; no permanent public URLs for private conversation media.
- Random opaque object identifiers; no phone numbers, user IDs, or message text in object keys.
- Strict MIME allowlist, file-size ceilings by media type, magic-byte inspection, safe image decoding/re-encoding where appropriate, and malware scanning for supported formats.
- Reject SVG/HTML and executable formats unless a separately reviewed safe-processing path exists.
- Prevent path traversal, overwrite, cross-account intent reuse, cross-destination attachment, and replay.
- Idempotent completion and deletion; explicit state machine with immutable owner/destination binding.
- Rate limits, quotas, audit events, retention policy, backup deletion policy, and abuse-report integration.
- Never accept arbitrary `attachment_url` values from the client. The current API intentionally rejects them; retain that behavior until this contract is implemented.
- Signed URLs must be short-lived, scoped to one object and one operation, and never logged with credentials.

## Proposed states
`requested -> authorized -> uploaded -> quarantined -> accepted | rejected | review_required -> attached -> deleted`

Invalid transitions must fail closed. Expired intents and unreferenced uploads must be cleaned up by a scheduled server process with observable retry/dead-letter handling.

## Acceptance criteria
- A user cannot upload to, attach to, or retrieve media from another user's private conversation.
- A public room's visibility does not make private attachments public.
- Revoking membership or applying a personal block immediately prevents new download authorization.
- Client MIME, size, owner, destination, and storage path cannot override server values.
- Replays, duplicate completion, cross-intent substitution, and expired authorization are safely rejected.
- Deletion and expiry remove both metadata access and stored bytes within a documented service-level objective.
- Security, privacy, malware, quota, and lifecycle tests pass in staging before attachments are enabled.

## Current release truth
Message attachments remain disabled. The message API rejects client-provided `attachment_url`; this is intentional and must not be relaxed by a client-only change.
