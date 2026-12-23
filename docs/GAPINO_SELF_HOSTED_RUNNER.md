# Gapino self-hosted GitHub Actions runner

## Purpose
This is the fallback execution path when GitHub-hosted runners cannot be allocated. Both
`.github/workflows/quality.yml` and `.github/workflows/build-apk.yml` read the
repository variable `GAPINO_RUNNER_JSON`. If it is absent, they continue to use
`ubuntu-latest`. No runner is switched until the owner adds and verifies one.

## Recommended host for Flutter Android builds
Use a dedicated Ubuntu 22.04/24.04 x64 VM with at least 4 vCPU, 8 GB RAM and 80 GB SSD.
These are practical project recommendations, not GitHub's formal minimum requirements.
The existing 512 MB API test instance is not suitable for Android builds.

## Owner setup (one-time)
1. Create a dedicated Linux VM. Do not put production database credentials or payment/SMS
   secrets on the runner. Do not run unrelated services on it.
2. In this private repository open Settings -> Actions -> Runners -> New self-hosted runner.
3. Select Linux x64 and follow the exact download, checksum, extraction and configuration
   commands GitHub displays. The registration token is short-lived; never paste it into
   chat, a commit, an issue, or this document.
4. During configuration, add the custom label `gapino` (keep default labels).
5. Configure the runner as a service, start it, and verify GitHub shows it as Online/Idle.
6. In Settings -> Secrets and variables -> Actions -> Variables, create repository variable:
   - Name: `GAPINO_RUNNER_JSON`
   - Value: `["self-hosted","linux","x64","gapino"]`
7. Dispatch the quality workflow first. Confirm both jobs complete. Then dispatch the APK
   workflow and inspect the artifact; do not treat an artifact as release-approved until
   source, test, signing, and device gates pass.

## Safety and operations
- Keep the repository private. Never expose this runner to untrusted public fork pull requests.
- Use a dedicated, least-privilege machine and keep Ubuntu, runner software and build tools
  updated. Restrict outbound access where practical; GitHub Actions requires outbound HTTPS.
- Do not store long-lived production credentials on the runner. Prefer short-lived credentials.
- Monitor disk space and logs; remove old build caches/artifacts when safe.
- A self-hosted runner avoids GitHub-hosted runner compute charges, but the VM, storage and
  bandwidth still cost money. It does not itself fix billing/account policy restrictions
  that disable Actions entirely.
- If the account-level Actions service itself is disabled, use an independent CI provider
  or resolve the account restriction; a self-hosted runner cannot bypass a disabled service.
