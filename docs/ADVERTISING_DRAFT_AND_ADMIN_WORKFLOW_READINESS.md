# Gapino — Advertising Draft and Admin Workflow Readiness Audit

Date: 2026-12-27
Source inspected: `lib/main.dart` on the active review branch.
Method: static source inspection; no ad was submitted or published.

## 1. Advertising center is a local draft editor, not an ad service

The `AdCenterPage` currently:
- supports five fixed ad slots (Home, Discovery, Gold/Rewards, Messaging, YOU & ME);
- loads title, description, contact, status and duration from device-wide SharedPreferences keys `gapino_ad_<slot>_*`;
- saves each field locally and uses rollback attempts if one of the writes fails;
- labels saved entries as `ذخیره‌شده محلی`;
- explicitly tells the user that the draft is only on this device and has not been submitted for publication.

There is no server submission, advertiser identity, billing/order record, moderation queue integration, campaign scheduling, impression/click tracking, targeting, budget enforcement, or publication lifecycle in this page. These five slots are local editor positions, not live inventory.

## 2. Cross-account privacy risk

The ad draft keys do not include the Supabase Auth user UUID and the page does not listen for auth changes. A second account on the same installation can therefore load and edit the first account's local draft title, description, contact information, status and duration. This is a cross-account data isolation issue, particularly because contact fields may contain personal or business contact details.

Interim containment should use a single account-scoped storage helper and invalidate pending loads/saves when the authenticated user changes. Do not migrate the existing global draft keys automatically to the first account that signs in.

## 3. Management page behavior

The management page explicitly leaves ad review/publication, group/channel administration, and user/access administration disabled pending secure server integration. This is safer than exposing mock controls as if they performed real administrative actions. The reports/moderation entry is separately connected to the online moderation reports page; it must continue to rely on server-side authorization.

## 4. Required server-side ad lifecycle

A production ad system needs, at minimum:
1. advertiser ownership bound to the authenticated user (not a client-supplied owner UUID);
2. draft/create/update/submit/cancel lifecycle with server validation and immutable audit events;
3. moderation states (submitted, approved, rejected, changes requested, paused, expired);
4. slot/format eligibility and creative validation;
5. budget, pricing, duration, payment/order state, refunds and chargeback handling;
6. schedule and delivery eligibility enforced server-side;
7. impression/click event validation and abuse controls;
8. reporting/settlement and advertiser-facing receipts;
9. role-restricted moderator/admin workflows with MFA step-up for high-impact actions;
10. privacy, retention, and contact-field access rules.

Do not activate a UI publish button until the server workflow and payment/settlement path exist.

## 5. Non-actions

No Dart source was changed. No draft was submitted, no ad was published, no campaign/payment was created, and no server/database mutation, test, analysis, app execution, CI or build was performed.
## Account-scoped local draft storage — 2026-12-27

The five advertising draft slots now derive all five fields (title, description, contact, local status and proposed duration) from the authenticated Supabase UUID through `_accountPreferenceKey()`. The existing UI still describes these as device-local drafts, not submitted or published campaigns.

The old unsuffixed `gapino_ad_*` preferences are intentionally not migrated or deleted because their owner cannot be determined. No advertiser identity, server submission, moderation, billing, scheduling or publication capability was added. Runtime verification of account switching and legacy preservation remains pending.
