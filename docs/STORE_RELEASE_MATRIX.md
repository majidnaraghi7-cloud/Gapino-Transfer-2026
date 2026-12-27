# Gapino Android Store Release Matrix

Status: preparation plan only. No signing key has been generated, no store upload has occurred, and no build/test workflow has been run.

## Shared application identity

- Android application ID: `com.gapino.app` (fixed).
- One source tree and one release version for both stores.
- Keep the application ID and release signing identity stable across updates.
- Never commit a keystore, `key.properties`, passwords, tokens, or signing material.

## Store outputs

| Store | Primary artifact | Additional artifact | Release rule |
|---|---|---|---|
| Myket | Signed release APK | AAB only if the current Myket publisher console explicitly accepts it | APK remains the compatibility path until verified against current publisher requirements. |
| Cafe Bazaar | Signed release APK as compatibility path | AAB plus the Bazaar-specific companion file produced by the official Bazaar bundle-signing process, when submitting as an App Bundle | Bazaar's developer channel confirms AAB support and points developers to its bundle signer and BIN generation workflow. Verify the current official instructions and tool version before implementation. |

Do not assume that a generic Google Play AAB is directly uploadable to Bazaar without the Bazaar-specific signing/companion-file process. Do not assume Myket accepts AAB until its current publisher documentation or console confirms it.

## Build pipeline design

1. Generate Android platform files deterministically from the pinned Flutter toolchain, then verify the generated Gradle DSL and Android Gradle Plugin versions.
2. Apply the same secure release signing configuration to release APK and AAB outputs.
3. Produce the universal APK for both stores.
4. Produce the AAB as a separate artifact.
5. For Bazaar AAB submission, run the current official Bazaar bundle-signing workflow and retain its required companion artifact alongside the AAB.
6. Verify package ID, version name/code, signing certificate fingerprint, artifact existence, and artifact hashes before packaging release outputs.
7. Publish separate, clearly named artifacts; never automatically upload or publish them to either store.

## Signing-secret contract (not yet configured)

Expected GitHub Actions secrets, subject to final implementation review:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`
- `ANDROID_STORE_PASSWORD`

At build time only, decode the keystore into a temporary runner path, write a temporary `android/key.properties`, and remove temporary signing files after artifact generation. Fail closed if any required secret is absent. Never print secret values or upload the keystore/key.properties as artifacts.

The keystore must be a persistent owner-controlled release key with a secure backup outside GitHub. Do not generate a new key for every workflow run. The user must retain control of the key and recovery copy.

## Release gates

- Confirm current Myket accepted formats and signing requirements from its publisher console/documentation.
- Confirm current Bazaar AAB + bundle-signer + companion-file instructions from Bazaar's official documentation.
- Confirm stable Android application ID is `com.gapino.app`.
- Configure the four signing secrets securely; do not send credentials in chat.
- Confirm Supabase URL and publishable key are configured as repository secrets.
- Resolve email OTP template configuration before claiming email login works.
- Run the explicitly authorized build, static analysis, and tests; inspect both artifacts and signing certificate.
- Upload manually for review only after the owner authorizes publication.

## Safety and execution boundary

This document does not authorize workflow dispatch, tests, Flutter analyze, app execution, APK/AAB builds, live Supabase changes, store uploads, deployment, merge, or release. Those actions remain blocked until explicit authorization.
