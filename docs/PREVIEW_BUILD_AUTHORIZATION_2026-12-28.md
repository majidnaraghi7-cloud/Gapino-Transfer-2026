# Gapino preview-build authorization

The approved temporary build channel is an **internal preview APK**. It is separate from the production release process.

## How to authorize a preview build

1. Open the repository's GitHub Actions page.
2. Select **Build Gapino Preview APK**.
3. Choose **Run workflow** on the development branch.
4. Explicitly enable **I authorize creation of an internal preview APK for Gapino**.
5. Start the workflow and wait for GitHub Actions to finish.
6. Download the artifact named `gapino-android-preview-apk`. It is an internal debug-signed APK and is retained for 7 days.

If the confirmation input is false or omitted, the workflow stops before checkout/build steps.

## Boundaries

- The workflow is manual-only; it does not build on every commit.
- It does not run Flutter Analyze or tests.
- It does not produce a production-signed APK/AAB, publish to Bazaar/Myket, create a release, or merge the development branch.
- Preview artifacts are for internal installation and feedback only.
- Supabase public URL and publishable key must be configured as repository secrets.
- Firebase push requires a publisher-owned Firebase project and local/CI configuration. Do not commit Firebase service-account credentials.
- Production signing, store publication and release automation require a separate explicit approval.

This is a temporary preview-build authorization path until the main Gapino version is ready.
