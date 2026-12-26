# Gapino — Social Discovery, Follow, Stories and Live Privacy Static Audit

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Method: read-only static source inspection.

## Scope and evidence boundary

Reviewed `lib/features/you_and_me_page.dart`, the previously recorded navigation/profile/privacy/settings audits, and the PHP API/schema findings already documented. This review is limited to source behavior and does not establish production deployment, runtime behavior, or legal compliance.

No source code, database object, account data, test, Flutter analysis, app execution, PHP/Composer command, workflow, migration, RPC, or APK/AAB build was changed or run.

## Executive result

The current YOU & ME surface is a local social showcase, not a connected social network. People and their displayed follower/following counts are hard-coded sample records; follow state, text stories, profile details and live-audience preferences are persisted on the device. No server-backed follow graph, story publication/feed, media upload, live broadcast service, or audience authorization path is demonstrated by the inspected source/API.

## Findings

### SOC-01 — Discovery people and social metrics are sample data
**Evidence:** The page defines a static `_people` collection with sample names, handles, biographies and follower/following count labels. Search and following-only filtering operate over that in-memory list.

**Impact:** Displayed profiles and metrics must not be interpreted as registered users or live social statistics. Following a sample profile does not create an online relationship.

**Required direction:** Replace samples with an authenticated, paginated discovery endpoint and explicit profile DTO. Label sample content unmistakably until that service exists; do not infer real identity or popularity from hard-coded values.

### SOC-02 — Follow/unfollow is device-local
**Evidence:** `_toggleFollow()` updates the local `_following` set and writes sorted handles to `gapino_you_me_following` in SharedPreferences. The clear-following action explicitly says it affects only the local list.

**Impact:** Follow state is not shared with another device or another user and cannot drive a server-authorized follower feed.

**Required direction:** Define follow-request/acceptance rules, private-account behavior, block precedence, idempotent follow mutations, counts and pagination. Store the graph server-side and scope all reads/writes to the authenticated account.

### SOC-03 — Stories are text-only local notes, not published stories
**Evidence:** `_createLocalStory()` accepts text up to 240 characters, stores up to 30 unique entries in `gapino_local_stories`, and labels the result as saved only on this device and not published. Edit/delete/clear operations update that same local list.

**Impact:** There is no cross-user story feed, media story, expiry lifecycle, viewer list, moderation or server-side audience enforcement.

**Required direction:** Before implementation, define story formats, expiry, visibility, replies, reporting, retention and deletion. Implement authenticated upload and private media authorization only after the identity/Storage trust boundary is resolved.

### SOC-04 — Live audience and comment switches are local preferences only
**Evidence:** `_liveAudience` accepts the values «همه», «دنبال‌کنندگان» and «فقط من» and is loaded from `gapino_live_audience`; `_liveCommentsEnabled` is loaded from `gapino_live_comments`. The shared save helper writes these values to SharedPreferences. The inspected feature contains no live-session creation, stream provider, viewer authorization or server preference API.

**Impact:** Selecting an audience value does not restrict access to an actual stream. These settings must not be presented as enforceable privacy controls while no streaming backend exists.

**Required direction:** Keep the UI explicitly in preview/local-preference mode. For a future live service, enforce audience and comment permissions on the server/provider, define host/moderator controls, block/report handling, consent, retention and abuse response; never rely on a client-side switch as access control.

### SOC-05 — Two profile editors have inconsistent local field limits
**Evidence:** The YOU & ME local profile editor in this file accepts display name up to 40 characters and bio up to 160. The separate profile editor was recorded in `docs/PROFILE_PRIVACY_AND_DISCOVERABILITY_REVIEW.md` with limits of 30 and 120. Both write the same SharedPreferences keys.

**Impact:** The same local profile can be edited under different limits depending on entry point. This inconsistency must be resolved before adding a server contract.

**Required direction:** Choose one product limit, use one shared validation/normalization rule across all profile entry points, and mirror it in the eventual server DTO/validation.

## Positive safeguards

- Local-only follow/story/profile operations use explicit local wording in several confirmation and success messages.
- Story count and text length are bounded locally.
- Follow/story/profile writes check SharedPreferences results and attempt to restore prior state on failure.
- Live audience values are normalized to an allow-list when loaded.

## Priority order

1. Keep sample people, metrics, stories and live controls clearly labelled as local/demo.
2. Resolve the duplicate profile editor limits and centralize validation.
3. Decide public/private profile defaults, discoverability consent and follow semantics.
4. Design server-backed discovery and follow graph with block-aware authorization.
5. Design story/media and live-session contracts only after identity, media authorization and moderation prerequisites.
6. Add privacy, abuse, account-switch and authorization tests only after the owner lifts the verification hold.

## Non-actions

No application execution, Flutter analysis/test, PHP/Composer command, API request, workflow dispatch, database query/write, migration, RPC, deployment, source-code change or build was performed. The active no-test/no-execution/no-build/no-database-write hold remains in force; `main` remains untouched.
