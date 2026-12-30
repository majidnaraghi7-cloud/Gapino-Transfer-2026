# Gapino — Version Safety & Recovery Rules

## Canonical project identity (baseline: 2026-12-30)

- Repository: `majidnaraghi7-cloud/Gapino-Transfer-2026`
- Active development branch: `work/gapino-six-axis-2026-12-29`
- Verified baseline commit: `208d8e891d35c28eb6e2e8a71412d6977dc9c207`
- Immutable recovery branch: `backup/gapino-six-axis-2026-12-29`
- This baseline is a source checkpoint, not a claim that the app is release-ready.
- `main` is not the active development source for this project baseline.

## Non-negotiable rules

1. Never develop directly on `main`, and never treat `main` as the newest version merely because it is the default branch.
2. Never delete, rename, force-push, reset, or overwrite the active branch or a `backup/*` branch.
3. Before any risky operation (merge, rebase, bulk edit, dependency migration, generated-code replacement, release build), create a new dated backup branch at the exact current active-branch SHA.
4. Every workstream uses its own branch created from the latest confirmed active SHA. Do not let parallel workstreams overwrite one another.
5. Integrate work only through a pull request. Review the diff and verify the source and destination branch names before merging.
6. Do not merge a branch just because it compiles. Confirm tests and the affected feature's acceptance criteria.
7. Never put credentials, API keys, signing keys, service-role keys, OTP secrets, or production payment secrets in Git.
8. Do not run expensive build workflows repeatedly after runner-startup failures. Diagnose the runner issue first; prefer local/static checks when appropriate.
9. Do not publish an APK or deploy backend changes without the owner's explicit release approval.
10. Record every meaningful operation in `OPERATIONS_LOG.md` with timestamp, branch, before/after SHA, action, result, and recovery point.

## How to identify the newest valid version

The newest valid version is NOT whichever branch has the newest-looking name or timestamp. It is the active branch named above, at its current GitHub HEAD SHA, after verifying:
- the branch exists in the canonical repository;
- its HEAD commit and parent history are readable;
- the project tree contains the expected app source and scope;
- no unreviewed operation has replaced the branch;
- relevant checks/acceptance evidence are recorded.

At the start of every work session, fetch the active branch HEAD and compare it with the latest recorded checkpoint in `ACTIVE_VERSION.json`. If HEAD differs, inspect the intervening commits and update the registry only after confirming the change is intentional.

## Safe operation sequence

1. Read `ACTIVE_VERSION.json` and this document.
2. Fetch the active branch HEAD from GitHub; do not rely on chat history.
3. If the active HEAD changed since the last checkpoint, inspect commits and diffs.
4. Create a dated backup branch from the exact current HEAD before risky changes.
5. Work in a dedicated feature branch.
6. Review diff, run relevant low-cost checks, and record results.
7. Open a PR into the active branch. Do not target `main` by default.
8. After owner approval and successful verification, merge; then update `ACTIVE_VERSION.json` and append to `OPERATIONS_LOG.md`.
9. Create a new dated backup checkpoint after the merge.

## Recovery

If a new change breaks the project:
- stop further writes;
- identify the last known-good SHA from `ACTIVE_VERSION.json` and `OPERATIONS_LOG.md`;
- compare the damaged branch with the matching `backup/*` branch;
- restore by creating a new recovery branch from the backup SHA and opening a PR;
- do not force-reset the active branch as the first response.

## Protection still required in GitHub settings

At the time this control plan was prepared, GitHub reported branch protection disabled for both `main` and the active development branch. Repository settings must be configured to:
- require pull requests before merging to `main` and the active branch;
- require at least one approval where the plan permits it (owner may be the sole reviewer);
- block force pushes and branch deletion;
- require conversation resolution;
- restrict direct pushes to the owner/maintainers;
- protect `backup/*` branches from updates and deletion.

These repository settings are not changed by this document. Confirm them in GitHub Settings before treating the protection layer as fully enforced.

## Cost and device constraints

- Do not add paid services or mandatory desktop-only tools.
- Do not add always-on CI workflows solely to track versions.
- Version identity and operation history must remain inspectable from GitHub mobile.
