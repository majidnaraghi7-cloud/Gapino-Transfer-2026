# Gapino Authentication Bridge — Architecture Decision

## Decision status

Proposed; not deployed. This document records the Supabase bridge safeguards based on the repository and Supabase project state.

> **Sequencing supersession (2026-12-26):** The Supabase-first recommendation below is historical and is superseded for the first authentication milestone by `docs/AUTH_PHASE1_PHP_FIRST_DECISION.md` and the consolidated `docs/WP00_AUTHORITY_AND_SESSION_DECISION_RECORD.md`. Phase 1 is PHP-first because the existing PHP OTP path is the lower-change first milestone; this does not declare PHP the permanent cross-service identity authority. Supabase remains a separately gated bridge. All credential-separation, verified-mapping, dual-proof linking, private Storage and no-service-role-in-Flutter safeguards in this document remain applicable. No implementation is authorized.



## Verified current state

- Flutter `ApiService` signs in through the custom PHP API's `/v1/auth/request-otp` and `/v1/auth/verify-otp` endpoints.
- The PHP API issues its own seven-day HS256 JWT using `JWT_SECRET`. This is not a Supabase Auth access token.
- The PHP API stores users in its own PostgreSQL `users` table. The repository does not establish that this database is currently deployed or populated.
- Supabase currently reports zero rows in `auth.users` and zero rows in `public.profiles`.
- `public.profiles.id` is a UUID primary key with a foreign key to `auth.users(id) ON DELETE CASCADE`.
- Storage buckets are private and Storage RLS expects a verified Supabase-compatible user JWT.

## Recommended direction

Use Supabase Auth as the canonical identity provider for new sign-ins, while retaining the PHP API for application-specific operations during a staged migration.

The mobile app should obtain a real Supabase Auth session (phone OTP after a supported SMS provider is configured). The Supabase Flutter client should use that session for Storage, Realtime, and RLS-protected database operations.

The PHP API should stop treating its private HS256 token as a Supabase credential. It should validate Supabase-issued access tokens using a maintained JWT verification library and the project's published signing-key set, then map the verified Supabase user UUID to the PHP API's user record. The mapping must be explicit and unique; never assume a phone number or a client-supplied UUID is sufficient proof of identity.

For new accounts, provision the PHP `users` record using the verified Supabase user ID as its stable external identity (or store a dedicated unique `supabase_user_id` mapping if the existing PHP primary key cannot safely be aligned). Never accept this mapping from an unverified client request.

## Existing account migration

Do not bulk-create, delete, or rewrite users until the deployed PHP database has been inspected and backed up.

Before migration:
1. Confirm whether the PHP API database is deployed and whether it contains real user accounts.
2. Export a protected inventory of user IDs and normalized phone numbers; do not export OTP hashes or bearer tokens into the repository.
3. Define a one-to-one mapping from existing PHP users to Supabase Auth users.
4. Verify phone ownership through a fresh OTP flow before linking accounts where the identity cannot be proven safely.
5. Preserve existing PHP user IDs and data; add a unique mapping column/table if necessary rather than rewriting foreign keys in bulk.
6. Back up both systems and plan rollback before any production migration.

The current Supabase counts (zero Auth users and zero profiles) do not prove that the separate PHP database is empty.

## Why not reuse the current HS256 token?

The current PHP token is signed with a shared secret and is intended for the PHP API. Sharing that secret with the Android client or configuring it as a project-wide Supabase signing secret would create unnecessary risk and couple unrelated services to one secret.

Supabase documentation describes third-party JWT integration and custom signing-key approaches, but the current project has not been configured with a trusted third-party identity provider or an imported signing key. Do not treat the current PHP JWT as trusted by Storage.

## Flutter integration sequence

After Supabase Auth phone sign-in is configured and the identity mapping is agreed:

1. Add the compatible `supabase_flutter` dependency.
2. Supply only the project URL and publishable key to the mobile app through build-time configuration. A publishable key is not a service-role key.
3. Sign in with Supabase Auth and keep the Supabase session refreshed by the SDK.
4. Keep the PHP API token separate until the API has been migrated to validate Supabase JWTs. Do not place the PHP token in Supabase's `accessToken` callback.
5. Use the Supabase session for private Storage operations and short-lived signed URLs.
6. Only then implement upload/download UI and database references.

## Configuration still required

- A supported SMS provider configured for Supabase Auth phone OTP, including delivery templates and rate limits.
- Confirmation of the deployed PHP database and its account inventory.
- A server-side JWT verification and account-mapping change in the PHP API.
- Supabase project URL and publishable key supplied through safe app configuration. No secret/service-role key belongs in Flutter or the Git repository.

## Explicit hold

No production Auth settings, user records, OTP providers, signing keys, or account mappings were changed as part of this decision. No Flutter source was changed because the identity contract and SMS provider are not yet ready.

The project owner's hold on Flutter analysis, tests, app execution, and APK builds remains in force. Do not run those operations until explicitly authorized.
