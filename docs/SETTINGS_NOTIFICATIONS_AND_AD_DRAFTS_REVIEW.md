# Gapino — Settings, Notifications and Advertising Drafts Review

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Method: static inspection only.

## Executive summary

The settings page is explicit that notification and sound choices are local preferences and that online services are not connected. The ad center similarly labels its five ad slots as local drafts, not submitted or published campaigns. These disclosures are positive, but the product still needs server-backed notification preferences, real push delivery, campaign submission/moderation, and clear lifecycle/consent behavior before commercial release.

## Findings

### SET-01 — Notification switch does not configure push delivery
**Evidence:** `SettingsPage` stores `gapino_notifications` in SharedPreferences and labels it a local preference. The inspected API has no device registration, push-token or notification-preference endpoint.

**Impact:** Turning the switch on/off is not equivalent to enabling/disabling remote push notifications. There is no demonstrated push delivery provider or server preference enforcement.

**Remediation:** Integrate a push provider only after defining consent and privacy policy; register per-device tokens securely, support token rotation/revocation, synchronize user preferences server-side, and remove device tokens on logout/account deletion.

### SET-02 — Sound and motion settings are device-local
**Evidence:** `gapino_sound` and `gapino_motion_effects` are stored locally. Motion preference updates the in-app `GapinoMotion.enabled` notifier.

**Impact:** Preferences do not follow the user across devices. This is acceptable for device-specific accessibility/display settings, but should be clearly classified as local rather than account-wide.

**Remediation:** Keep motion and sound device-local by design and label them accordingly; distinguish them from account-level notification and privacy settings.

### SET-03 — Notification default is enabled
**Evidence:** The notification preference defaults to true when no stored value exists.

**Impact:** A future push implementation must not treat this local default as proof of user consent to receive all categories of notifications.

**Remediation:** Obtain platform permission and meaningful category-level consent when push is introduced; store server preference only after explicit user choice and honor OS permission state.

### ADS-01 — Ad center is a local draft editor, not a campaign submission workflow
**Evidence:** The UI describes up to five independent drafts saved on the device. It explicitly says submission, scheduling and real publication require an advertising service and management panel. The inspected API has no campaign endpoints.

**Impact:** Users cannot actually submit ads, track review status, pay for campaigns or receive publication outcomes.

**Remediation:** Design a server-side campaign lifecycle (draft, submitted, under review, approved/rejected, scheduled, active, paused, completed), authenticated ownership, validation, moderation, billing reconciliation and audit history.

### ADS-02 — Local ad drafts need account/device lifecycle rules
**Evidence:** Draft fields use SharedPreferences keys `gapino_ad_<index>_...`; they are not bound to an authenticated account in the inspected flow.

**Impact:** On shared devices, drafts may remain available across account changes and could be mistaken for another account's data.

**Remediation:** Decide whether drafts are device-local or account-owned. If device-local, label and protect them accordingly; if account-owned, move to authenticated server storage. Clear or isolate private drafts on logout/account switch as appropriate.

### ADS-03 — Campaign consent and advertising safety controls are not defined in the inspected flow
**Evidence:** The ad center captures title, description and contact information locally. No server-side content review, advertiser verification, report mechanism or campaign policy endpoint was found.

**Impact:** A future public advertising feature needs safeguards against scams, prohibited goods/services, misleading claims, privacy leaks and abusive contact details.

**Remediation:** Define advertiser terms, prohibited categories, moderation criteria, privacy notice, reporting/appeal route and human review escalation before enabling submissions.

## Positive safeguards

- Settings page labels notifications and sound as local preferences.
- Settings page explicitly says online services are not yet connected.
- Ad center clearly distinguishes local drafts from real submission/publication.
- Draft loading failure disables saving to avoid overwriting prior local data.
- The settings save path uses per-key in-flight guards and attempts to restore the previous value if persistence fails (as recorded in the inspected implementation).

## Priority order

1. Preserve truthful UI disclosures until services are live.
2. Define device-local versus account-synced preference categories.
3. Add push consent, device registration, token lifecycle and server preferences.
4. Design campaign API and moderation/billing lifecycle before enabling ad submission.
5. Bind or isolate ad drafts across account changes and define deletion/retention.
6. Add privacy, abuse, and notification integration tests after the test hold is lifted.

## Scope and non-actions

Reviewed statically: `lib/main.dart`, `lib/api_service.dart`, `backend/public/index.php`, `backend/database/schema.sql`. No endpoint, PHP/Composer command, app, test, workflow, SQL, migration or APK was run. No source or database object was changed by this review. This is not an ad-policy or legal compliance certification.
