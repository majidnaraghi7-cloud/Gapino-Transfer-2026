# Gapino push delivery and Firebase setup

Status: source foundation only. This document does not mean FCM is configured or deployed.

## Android app prerequisites

1. Create a Firebase project owned by the Gapino publisher.
2. Register the Android application ID exactly as `com.gapino.app`.
3. Download that project's `google-services.json` and place it at `android/app/google-services.json` in the private build workspace. Never commit a service-account private key or other server credential.
4. The Gradle Google Services plugin is already conditionally applied only when that file exists.
5. The app includes Firebase Core and Firebase Messaging dependencies. Device-token registration starts only after Firebase initializes and the user grants notification permission.
6. The in-app notification preference controls registration; disabling it unregisters the current token.

## Supabase server prerequisites

The source includes:
- `device_push_tokens` registration RPCs (proposal SQL; not applied)
- a private delivery queue populated from new `public.notifications` rows (proposal SQL; not applied)
- the `send-push-notification` Edge Function (not deployed)

Set these Edge Function secrets only in the Supabase server environment:
- `FIREBASE_PROJECT_ID`
- `FIREBASE_SERVICE_ACCOUNT_JSON` (the complete service-account JSON)
- `GAPINO_PUSH_INTERNAL_SECRET` (a long random secret)

Never put the Firebase service-account JSON or internal secret in Flutter, GitHub source, or public build artifacts.

## Delivery scheduling

The worker accepts only `{ "mode": "drain" }` and requires the internal header `x-gapino-internal-secret`. Configure a server-side scheduler (Supabase Cron + pg_net, or a trusted external scheduler) to invoke the Edge Function every 30–60 seconds. Keep the internal secret in Vault/scheduler secrets. The worker claims a bounded batch, sends FCM HTTP v1 notifications, disables unregistered tokens, and retries transient failures.

## Current limitations

- No Firebase project configuration or service-account credentials are present in this repository.
- The SQL proposal has not been applied to the live database.
- The Edge Function has not been deployed and no scheduler has been installed.
- Android foreground system banners are not implemented yet; in-app notifications remain the foreground experience.
- Delivery is best-effort, not a guarantee of receipt; device permissions, network, FCM, and OS power policies apply.
