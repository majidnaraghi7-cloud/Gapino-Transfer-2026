# Gapino Supabase social data-plane source review

Status: source-only review. This document does not inspect a live Supabase project, read production data, alter policies, create migrations, or run tests.

## Important architecture correction

The active Flutter ApiService imports and uses `supabase_flutter` and issues direct PostgREST operations against Supabase tables such as `profiles`, `follows`, and `stories`. The PHP API in `backend/public/index.php` is a separate backend surface and is not the implementation used by the inspected Flutter methods for profile search, follows, and stories. Do not treat PHP endpoint hardening as proof that the Supabase data plane is protected. Both surfaces require separate inventories and authorization reviews if both remain deployable.

## Source-confirmed Flutter operations

- Profile search queries `profiles`, uses case-insensitive partial matching on username, excludes the current user, and returns up to 20 rows. The selected fields include profile visibility. The client query itself does not filter private visibility; security must be enforced by server-side RLS or a trusted RPC.
- `findUserByUsername` requires exactly one match. `findUserByPhone` is currently only an alias to username search and does not perform phone lookup.
- Following IDs are selected from `follows` for the current follower and accepted status.
- Story feed queries `stories` for non-expired records, ordered newest first, then queries author profile display names and avatars. The client query does not itself enforce the story visibility audience.
- Following profiles are fetched from `profiles` using the accepted followed IDs.
- Story update writes to `stories` by story ID; ownership is not included in the client-side filter. A strict RLS UPDATE policy must enforce author ownership.
- Story create/update/delete and follow/unfollow operations must be reviewed as direct table mutations, not trusted because the Flutter UI checks a local state.
- The API service has duplicated social-method implementations in separate portions of the same file; any later refactor must establish which class/mixin paths are active before changing behavior.

## Security conclusions and unknowns

1. The source query shape is not proof of a data leak. Supabase RLS may correctly restrict rows and mutations. However, the checked repository files do not establish the live RLS policies or whether RLS is enabled on every exposed table.
2. Before enabling social discovery or publication, verify RLS is enabled for every exposed table and default-deny policies exist for anonymous and authenticated roles.
3. Profile search must expose only discoverable profiles and only the minimum fields. Consider replacing broad substring search with an exact/controlled prefix search RPC, rate-limited server-side, to reduce enumeration.
4. Story SELECT policy must evaluate expiry, audience, accepted follow relationship, profile privacy, author ownership, and both directions of personal block. A client-supplied visibility field or client-side filter is never authorization.
5. Story INSERT/UPDATE/DELETE must bind author_id to auth.uid(); UPDATE and DELETE must not rely on row IDs alone.
6. Follow INSERT/UPDATE/DELETE must bind follower_id to auth.uid(), reject self-follow, enforce private-profile request/approval transitions, and prevent blocked pairs.
7. Profile field updates must prevent users from changing privileged metadata, moderation roles, IDs, or other users' rows.
8. Supabase Auth OTP/session behavior is the active Flutter authentication path. The PHP JWT/OTP flow should not be assumed to provide protection for Supabase sessions. Verify provider configuration, redirect/deep-link handling, rate limits, CAPTCHA/abuse controls, session refresh/revocation semantics, and account recovery separately.
9. Realtime subscriptions, if enabled, must inherit the same RLS restrictions and must not broadcast private stories or profile changes to unauthorized subscribers.

## Required read-only verification packet

Before any policy or schema change is proposed:
- Inventory all exposed tables, views, RPCs, storage buckets, grants, RLS-enabled flags, and policies in the linked Supabase project using read-only catalog/API inspection.
- Export the current policies and grants as a baseline; identify tables with RLS disabled or policies broader than intended.
- Map each Flutter direct read/write to its exact policy and auth.uid() condition.
- Inspect storage policies separately for avatars and story media.
- Verify realtime publication membership and authorization settings.
- Compare Supabase schema/policies with the separate PHP/Postgres schema so product features are not implemented against two inconsistent sources of truth.
- Prepare additive, reversible migrations and acceptance checks for later explicit approval only.

## Freeze boundary

No Supabase project was queried by this source review. No database/catalog API was called, no data was read, and no schema, RLS, grant, bucket, Auth, or provider setting was changed. Do not run tests, Flutter analysis, app execution, PHP/Composer, CI, deployment, or APK/AAB builds while the existing freeze remains active.
