# Gapino — Full-Structure Defect Audit & Repair Register

- Audit opened: 2026-12-23
- Audited working branch: `work/gapino-superapp-redesign`
- Audited branch head at register creation: `86398688862b470dc6addd00e130bb0f00050674`
- Product rule: repair and complete only the previously approved Gapino scope. Do not add product features.
- Release rule: no APK is release-ready until automated checks, Android build, backend/database validation and physical-device tests pass.

## 1. Audit coverage

The audit covers the full current source tree and its development history, including:
- Flutter app shell, navigation, Persian/RTL presentation and lifecycle handling.
- API client, login/session restore, message cache and offline outbox.
- PHP API, authentication/OTP, authorization, chat requests, messaging, groups, moderation and revenue routes.
- PostgreSQL base schema and migrations 002–008.
- Admin, Gold/wallet, ads/services and payment state transitions.
- Speed Race and Mystery Case source, plus Flutter/Godot Android embedding proof.
- GitHub Actions, branch ancestry, pull-request chain and APK artifact generation.

This register is a living record. A source change is not marked verified until its relevant automated checks and runtime/device checks have actually completed.

## 2. Confirmed repairs already committed on the working branch

| Area | Repair | Commit | Verification |
|---|---|---|---|
| API transport | Remote API endpoints must use HTTPS; cleartext HTTP is limited to localhost/127.0.0.1 | `8317bcf70e16db47925d725b3b42aded7f9d9c04` | Read-back verified; no successful CI run yet |
| Session recovery | Corrupt or incomplete cached user data no longer leaves a token active or crashes restore; invalid session cache is cleared | `dd9c47593ed9dc3442fda49e5f10b4be438bdf1f` | Read-back verified; runtime test pending |
| Offline outbox ownership | Queued messages are tagged to their originating account; messages without an owner are quarantined instead of being sent under an arbitrary active account | `dd9c47593ed9dc3442fda49e5f10b4be438bdf1f` | Read-back verified; account-switch test pending |
| Conversation cache isolation | Message cache keys include account identity; asynchronous refresh stores data under the account that initiated the request | `86398688862b470dc6addd00e130bb0f00050674` | Read-back verified; account-switch test pending |

## 3. Confirmed defects and release risks

### P0 — Must be resolved before release

1. **Build/test infrastructure is not producing executable evidence.**
   - Recent quality and APK workflow jobs terminate with `failure`, `steps=null`, `logs_url=null`; the runner never starts.
   - This is not evidence that the source compiles or fails to compile.
   - Required: restore GitHub Actions runner execution, then run PHP syntax checks, Flutter analyze/tests and Android release build on the current head.

2. **Production integrations are not complete.**
   - Real SMS provider configuration and successful OTP delivery are not verified.
   - Payment checkout deliberately returns HTTP 501; signed provider callbacks and reconciliation are absent.
   - Managed image/file upload and ownership validation are absent; message attachments currently accept any syntactically valid HTTPS URL.
   - Production deployment, HTTPS termination, secret management, backups/restore and load tests are not evidenced.
   - These are existing approved capabilities that must be completed, not new features.

3. **Godot integration is still experimental.**
   - PR #9 is a draft and has no current successful Android build or device evidence for the Fragment host, score callback, lifecycle, touch, back navigation or performance.
   - Keep the architecture decision gate: one bounded end-to-end validation; if embedding is unstable or blocks delivery, consolidate the two approved games on the simpler reliable runtime without dropping their approved gameplay scope.

### P1 — Functional, security and data-integrity work

1. **General API abuse controls are incomplete.**
   - OTP request has a per-phone request limit, but a general rate-limit policy for message sending, user lookup, reports, group invitations, chat requests and ad/service submissions was not found in the reviewed API routes.
   - Add server-side limits and abuse tests without changing user-visible product scope.

2. **Message attachment trust is incomplete.**
   - HTTPS syntax validation does not establish that the URL belongs to Gapino, that the file is owned by the sender, or that its MIME type/size is safe.
   - Complete the already-planned storage flow and enforce ownership, allowed content types, size limits and access controls before enabling attachments for public use.

3. **Message history is capped, not paginated.**
   - Conversation and room message endpoints return at most the latest 100 messages and do not expose cursor/older-page retrieval.
   - The client currently refreshes by replacing its local cache with the returned page; history beyond the returned window needs a verified retention/loading strategy.

4. **Offline outbox failure handling needs an end-to-end pass.**
   - The current queue stops processing later messages after the first failed send. Transient network errors should preserve ordering, but permanent authorization/validation failures can keep later messages waiting indefinitely.
   - Define and test retryable vs permanent failure handling, visible failed-message state and recovery after reconnect. Do not silently discard unsent user messages.

5. **Database deployment/migration discipline needs verification.**
   - A consolidated `schema.sql` and incremental migrations 002–008 both exist.
   - No migration runner or applied-migration ledger was found in the reviewed tree.
   - Establish one deterministic fresh-install and upgrade procedure, verify every migration against a real PostgreSQL instance, and test upgrades from the earliest supported schema.

6. **Branch ancestry and integration are fragmented.**
   - The current working branch is 263 commits ahead and 3 commits behind `main` at the audit comparison.
   - Draft PR chain currently includes #3 → #4 → #7 → #8; PR #9 is a separate Godot spike targeting the working branch.
   - PR #8 currently targets `feature/gapino-real-3d-games`, not `main`. Do not merge out of order or bypass validation.
   - PR #5 (Ludo prototype) and alternate legacy game branches are outside the approved two-game launch scope and must not be pulled into the active product.

7. **Product documentation is stale in places.**
   - The root README on `main` still describes the older collection of games and does not reflect the approved two-game scope.
   - The existing product audit has sections that predate implemented group membership, read receipts, message actions and moderation.
   - Reconcile docs after code and behaviour are verified; documentation must not claim unfinished integrations are live.

### P2 — Reliability, usability and maintainability

- Expand automated coverage beyond the current small widget-test set to include API contract tests, database migration tests, authorization matrix, two-account chat, duplicate/idempotency behaviour, offline queue and account-switch scenarios.
- Review all async UI paths for disposal races, mounted checks, overlapping polling, duplicate submissions and actionable errors.
- Review image/network failure states, Persian/RTL text overflow, small-screen layout, accessibility/touch targets and low-memory Android performance.
- Audit local game score/coin state against the server-backed wallet so local demo balances are never confused with purchased or monetized balances.
- Review admin action auditability, transaction boundaries and concurrent status updates.
- Review dependency versions, Android manifest/network configuration, release signing and artifact provenance.

## 4. Branch and pull-request controls

- Keep `main` unchanged until the validated integration chain is ready.
- Continue repairs on `work/gapino-superapp-redesign`.
- Reconcile the three commits currently on `main` but not yet incorporated into the working branch before any final merge sequence.
- Keep PRs Draft until all required checks are green and reviewable.
- Do not merge PR #9 merely to make the branch graph look complete.
- Do not reintroduce Ludo, chess, card games or other unapproved game modules into the launch experience.

## 5. Verification gates

A defect is closed only with the applicable evidence:

1. **Static:** PHP lint, Flutter analyze, formatting and dependency checks.
2. **Automated:** Flutter unit/widget tests, backend contract tests, PostgreSQL migration/integration tests and concurrency/idempotency tests.
3. **Build:** reproducible Android release APK from the exact candidate commit; artifact hash and source SHA recorded.
4. **Backend:** real OTP provider, database migrations, authorization, payment callback sandbox, upload/storage and backup/restore verified.
5. **Device:** install/upgrade, login/logout/account switch, offline/online messaging, two-account chat, group permissions, moderation, both approved games, orientation/back/lifecycle and performance on the target Honor Magic5 plus a lower-spec Android device.
6. **Release:** no unresolved P0/P1 defects, no placeholder checkout presented as live, and no unverified feature represented as complete.

## 6. Current status

- Whole-project audit: **in progress**.
- Source-only repairs above: committed and read-back verified.
- Automated checks: **blocked by GitHub Actions jobs failing before runner steps**.
- Android APK: **not built or verified for the current candidate**.
- Physical-device tests: **not yet performed for the current candidate**.
- Release readiness: **not approved**.



## 7. Additional repair recorded after the initial register

- **OTP transport hardening** — commit `56931fa0903b5110c5c3d82637d588069d3fd202`.
  - Production SMS provider configuration now requires a valid HTTPS URL and a non-empty provider token.
  - SMS cURL connection and total request timeouts are bounded (5 and 15 seconds), and HTTPS is enforced at the transport layer.
  - OTP verification rejects malformed phone numbers and non-six-digit codes before querying the database.
  - Source read-back verified. Automated PHP lint and real SMS-provider verification remain pending because the latest GitHub Actions jobs have not started runner steps.


## 8. Critical delivery blocker — runner allocation investigation (2026-12-23)

### Evidence gathered
- The default-branch diagnostics workflow was triggered successfully, proving the workflow definition and `workflow_run` event are active; its job then failed before any step ran.
- Diagnostics run `51315123649`, job `158523990454`: `runner_id=0`, empty runner name, zero steps, no artifacts.
- The latest quality workflow run before this correction showed the same pre-runner failure pattern. The repository's current Actions history contains hundreds of runs; recent push and pull-request validations repeatedly fail within seconds.
- GitHub Status reported Actions operational during the check; its public incident history did not show an Actions runner outage for 2026-12-23.
- Public GitHub community reports from other repositories show the same `runner_id=0` / no-steps signature and identify billing/budget blocks or account/repository-level restrictions as plausible causes. This is corroborating context, not proof of this account's exact cause.
- The available GitHub connection can read workflow runs and job metadata, but cannot read the private account's billing budget/payment state or repository Actions policy endpoint. No account-side restriction can therefore be conclusively confirmed or changed from this connection.

### Repository-side correction
- Updated `.github/workflows/quality.yml` in commit `26ad3c9fb1c614dc76c7b893bc6c9f177a00c163`.
- Branch pushes are no longer duplicated by a second quality run; pull-request events validate feature branches, while direct push validation remains on `main`.
- Added path filters, read-only contents permission, bounded job timeouts and concurrency cancellation for superseded validations.
- The workflow file was read back from GitHub and matches the committed content.
- New PR quality run `51324078359` was created. Its backend job `158554380136` and Flutter job `158554379704` both completed with failure before runner assignment: `runner_id=0`, empty runner name and zero steps. This confirms the repository-side deduplication change does not itself remove the external runner-allocation blocker.

### Required account-owner action to finish the root-cause repair
1. Open the failed run summary and inspect its **Annotations** for the exact rejection reason.
2. In GitHub account billing, inspect Actions included compute usage, payment method and the budget setting that stops usage when the limit is reached. For private repositories, Actions usage is charged to the repository owner.
3. In repository `Settings → Actions → General`, verify Actions is enabled and hosted runners are permitted; also check any owner-level policy.
4. If billing and policy are clear, send GitHub Support the failed run IDs `51315123649` and `51324078359`, job IDs `158523990454` and `158554380136`, and the evidence `runner_id=0`, empty runner name and zero steps. Only GitHub can inspect an account-side runner allocation rejection that is not exposed through the available API.

### Current honest status
- Repository-side duplicate workflow execution: **corrected in source and read-back verified**.
- External GitHub Actions runner allocation: **not yet repaired; account billing/policy evidence is inaccessible from the connected API**.
- No successful Flutter analysis, PHP lint, Android build or APK artifact is claimed.

## 9. Recheck after the account-level escalation decision (2026-12-23)

- Re-inspected the two newest quality runs after the workflow deduplication and audit-register commits:
  - Run `51324194088`, commit `1127a314148996350eb689c53c7fb7c9d5997fa1`: Flutter job `158554756850`, backend job `158554757210`.
  - Run `51324171386`, commit `1065ff594f3304c48ae077efeb7433b392a7ce4f`: Flutter job `158554681847`, backend job `158554682484`.
- Raw GitHub Actions Jobs API confirms all four jobs have `runner_id=0`, empty `runner_name`, `steps=[]`, and fail within approximately 5–8 seconds. The latest run is therefore a second independent confirmation that no runner has been allocated.
- The jobs API exposes no step logs because no step started. The connected GitHub integration also rejects access to the repository Actions runner/settings endpoints and cannot read account billing details. This is a hard visibility boundary, not evidence that billing is definitely the cause.
- **Decision:** stop making speculative workflow edits or triggering repeat runs. The next repair must be account-side: inspect the failed run's annotations in the GitHub web UI, Actions billing/budget/payment state, and repository/owner Actions policy. If those are clear, ask GitHub Support to investigate runner allocation for run `51324194088` and jobs `158554756850` / `158554757210`.
- Self-hosted runner remains a fallback, not an automatic switch: it requires a continuously available Linux host, secure registration, network access and ongoing maintenance. Do not incur hosting costs or expose a registration token without first choosing and authorizing the host.
- No source lint, test, Android build or APK is claimed as successful.
