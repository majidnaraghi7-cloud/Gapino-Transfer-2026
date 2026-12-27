# PR9 GitHub workflow safety review

## Findings

- `.github/workflows/build-apk.yml` is manual-dispatch only and declares `contents: read`. It performs dependency resolution, analysis, tests and APK generation only when explicitly dispatched. This work did not dispatch it.
- `.github/workflows/extract-zip.yml` previously checked out `main`, extracted a root ZIP into the checkout, and pushed a commit to `main` with `contents: write`. A manual dispatch from this branch could therefore have changed the protected default branch outside the PR review path.
- Replaced that workflow on the PR9 branch with a read-only workflow: it checks out the selected workflow ref, extracts the ZIP into the runner temporary directory, validates that a `pubspec.yaml` exists, and uploads the extracted source as a short-lived artifact. It no longer commits or pushes any source changes.
- `.github/workflows/gapino-diagnostics-report.yml` is restricted to completed workflow runs from the legacy Godot spike branch and has read-only Actions/Contents permissions. It was inspected but not changed.

## Safety boundary

- No workflow was dispatched.
- No artifact was created.
- No branch other than the PR9 head branch was modified.
- No build, test, Flutter analysis, live Supabase action, deployment or merge was performed.
- The safer ZIP workflow only takes effect on the default branch if the PR is later reviewed and merged by an authorized maintainer.
