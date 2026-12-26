# Supabase social cutover — current execution status

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Supabase project: `jibcjtvvzkixdcxzpzkm`

## Verified infrastructure facts

- A hosted Supabase project named Gapino is active and healthy.
- Before this work, the project already contained the social schema and private Storage buckets. The application source on this branch did not initialize Supabase; its API adapter used the legacy PHP service contract.
- At the time of inspection, `auth.users` and the social tables contained zero user records. No user-data migration was required or performed.
- The remote migration history was initially empty even though the schema already existed. Seven incremental migrations have now been applied and recorded. Their exact remote versions and names are listed in `supabase/migrations/README.md`; the SQL bodies are not yet mirrored as executable files in Git, so the repository is not yet a replayable migration set:
  - `20261226140245` — social block enforcement, content visibility, media audience policies, Realtime publication.
  - `20261226140407` — idempotent messages, direct/group conversation RPCs, moderator claim checks and moderation audit.
  - `20261226140703` — group conversation membership repair, story owner updates, follow cleanup on block.
  - `20261226141157` — RPC hardening, private SECURITY DEFINER helpers, duplicate index/policy cleanup.
  - `20261226141318` — opt-in username discovery for minimal profile cards.
  - `20261226141332` — private follow-request listing API.
  - `20261226141930` — follow-request/new-follower notifications.
- Supabase security, performance and health advisor checks currently return no warnings. This is not a substitute for application tests or a penetration test.
- No Supabase Edge Functions are deployed.

## Application source changes now on this branch

- Supabase Flutter initialization uses the project URL and publishable key. No service-role key is embedded in the app.
- Auth sessions are persisted through Flutter Secure Storage.
- A phone OTP sign-in gate now protects the main app. The SMS provider still needs configuration in Supabase Auth; the available project connector does not expose the SMS provider settings or credentials.
- The social API adapter now uses Supabase Auth and PostgREST rather than the old PHP endpoints for profiles, conversations, messages, groups, stories, follows, blocks, reports and notifications.
- Direct conversations are created through a server-side RPC with a pair lock and block checks. Group conversations are created/joined through a server-side RPC.
- Message retries use a server-side unique client message ID. The offline message queue and message cache now use Flutter Secure Storage and remain account-bound.
- Realtime subscriptions are wired for private/group messages, stories, follows, blocks and notifications.
- Username search is opt-in. It returns only minimal profile fields and does not read or upload the address book.
- Follow requests can be accepted/rejected. Blocking removes follow links and restricts private conversations, content visibility and message notifications.
- The in-app notifications center reads the notifications table and refreshes through Realtime.

## Still not complete

1. **Phone-book contact matching:** not active. The current safe discovery path is opt-in username search. A reviewed PSI/OPRF protocol is still required before address-book matching can be implemented.
2. **SMS delivery:** Supabase Auth phone OTP code exists, but the SMS provider, credentials, sender configuration, delivery callbacks and abuse monitoring are not verified.
3. **Media upload UI:** Storage buckets and audience-aware read policies exist, but image selection/upload/display is not yet wired into stories, posts or chats.
4. **Push notifications:** in-app Realtime notifications are wired; FCM/APNs device registration and push delivery are not configured.
5. **Admin assignment:** moderation access requires a trusted `app_metadata.role` claim (`admin` or `moderator`). No user exists yet and no role was assigned.
6. **Migration reproducibility:** the original Supabase base schema predates migration tracking and is not yet captured as a complete baseline in this repository. The seven remote migrations are recorded, but a fresh project still needs an approved baseline migration.
7. **Production operations:** domain/hosting, secrets, backups/restore, monitoring, incident response and provider readiness are not independently verified.
8. **Verification/release:** source verification workflow has been added and its run is pending. No APK/AAB, deployment, store submission or app handover has occurred.

## Current progress estimate

These are estimates of source/schema readiness, not measured test coverage:

- Supabase database and authorization hardening: 85%
- Core social client integration: 65%
- Realtime in-app delivery: 65%
- Media and external push providers: 10%
- Contact-book matching: 0%
- Verified production launch readiness: 0%

## Safety and release boundary

The app must not claim phone-book discovery, media upload, push delivery or production SMS until each is independently verified. Keep service-role credentials out of Flutter and Git. Do not hand over or publish the app until the user separately authorizes that final step.
