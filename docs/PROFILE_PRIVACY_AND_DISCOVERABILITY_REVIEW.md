# Gapino — Profile Privacy, Discoverability and Account Data Review

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Method: static inspection only.

## Executive summary

The current profile editor persists display name and bio only on the device. The backend schema has profile columns, but the inspected API does not expose profile read/update endpoints beyond the authenticated `/v1/me` response, which currently returns only id, phone, display_name, is_admin and is_blocked. Phone lookup is rate-limited but has no opt-out/discoverability consent. The product therefore has a mismatch between profile UI expectations and server-backed social identity.

## Findings

### PRIV-01 — Profile editing is local-only
**Evidence:** `ProfilePage` loads and saves `gapino_profile_display_name` and `gapino_profile_bio` through SharedPreferences. No API call is made. Backend users table has display_name/avatar_url/bio columns, but no profile update route was found.

**Impact:** Profile edits do not synchronize across devices and are not reliably visible to other users. Users may reasonably assume the displayed profile is their account profile when it is only local state.

**Remediation:** Introduce authenticated GET/PATCH profile contracts, strict server-side field validation and length limits, explicit response shape, conflict handling and audit timestamps. Make UI distinguish unsynced/local drafts from server-confirmed profile data.

### PRIV-02 — Phone-number discoverability has no user consent control
**Evidence:** `GET /v1/users/lookup?phone=...` performs exact phone lookup and returns id/display_name for any non-blocked match. It applies account/IP rate limits, but the inspected schema has no discoverability preference and the query does not check consent.

**Impact:** A user who does not want to be found by phone number has no visible opt-out control in the inspected implementation. Rate limiting mitigates abuse volume but is not a substitute for consent.

**Remediation:** Add an explicit discoverability preference, default to the privacy-protective choice, enforce it in the query, and provide a clear setting with explanatory text. Consider alternative user-controlled discovery mechanisms.

### PRIV-03 — Authenticated user response exposes internal account fields
**Evidence:** `auth()` selects id, phone, display_name, is_admin and is_blocked; `GET /v1/me` returns this user record directly. OTP verification returns the same field set.

**Impact:** Returning administrative and enforcement flags to the client is unnecessary for ordinary profile display and may encourage clients to treat them as authority. Client-visible flags must never authorize privileged actions.

**Remediation:** Define a minimal public/session DTO. Keep admin and moderation decisions server-side; if a UI needs a capability indicator, derive it from a server-authorized capability response without trusting client state.

### PRIV-04 — Profile field constraints differ between database and client
**Evidence:** Database permits display_name VARCHAR(80), bio VARCHAR(300); current local editor caps name at 30 and bio at 120. There is no server profile-edit route enforcing either limit.

**Impact:** Future clients or API callers could create values inconsistent with current UI expectations unless validation is centralized.

**Remediation:** Choose product-level limits, enforce them on the server and mirror them in the UI; normalize whitespace and reject invalid control characters.

### PRIV-05 — No visible profile privacy/visibility model
**Evidence:** The inspected users schema has no profile visibility, avatar visibility, bio visibility or contact-discovery preference fields. The local profile editor offers no privacy controls.

**Impact:** The product cannot currently express user choices such as private profile, limited bio visibility or hiding an avatar/contact discovery.

**Remediation:** Define privacy defaults and audience rules before adding social profile endpoints. Apply the same authorization predicate to profile lookup, conversations, posts, stories, groups and future search.

### PRIV-06 — Phone number is stored and returned in account/session payloads
**Evidence:** The users table stores phone as the unique account identifier; `auth()` and OTP verification include phone in the returned user object. `/v1/me` returns it as well.

**Impact:** A phone number is sensitive contact information and should not be included in broad profile DTOs or cached unnecessarily by the client.

**Remediation:** Separate private account identity data from public profile data. Return phone only from a narrowly scoped account-security endpoint when needed; avoid displaying or logging it in social surfaces.

### PRIV-07 — No account export/deletion or retention contract surfaced in inspected API
**Evidence:** The inspected route dispatcher contains no account export, account deletion, data correction or retention endpoints. Local caches/outbox are handled separately by the Flutter client.

**Impact:** Users have no demonstrated in-app workflow in the inspected API for account data lifecycle requests.

**Remediation:** Define export/deletion workflows, legal retention exceptions, deletion propagation, backups lifecycle and local-device cleanup. Require re-authentication for sensitive account actions and provide clear completion states.

## Positive safeguards

- API requests require HTTPS; the client rejects non-HTTPS base URLs.
- Exact phone lookup is rate-limited per account and IP, with advisory locking to serialize checks.
- Profile editor checks SharedPreferences write results and attempts to restore previous values on failure.
- The current lookup response is limited to user id and display name rather than returning the full user row.

## Priority order

1. Decide profile visibility and phone discoverability defaults.
2. Split public profile DTO from private account/security data.
3. Implement authenticated server-backed profile read/update with validation.
4. Add consent-aware lookup and corresponding settings.
5. Define export/deletion/retention and local cache/outbox cleanup contracts.
6. Add authorization/privacy regression tests after the test hold is lifted.

## Scope and non-actions

Reviewed statically: `lib/main.dart`, `lib/api_service.dart`, `backend/public/index.php`, `backend/database/schema.sql`. No app, API endpoint, PHP/Composer command, test, SQL, migration, workflow or APK was run. No source or database object was changed in this review. This is not a legal privacy assessment.
