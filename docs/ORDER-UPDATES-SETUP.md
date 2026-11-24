# Order updates setup

## Apply database setup

Run `supabase/setup-order-updates.sql` in the project's Supabase SQL Editor. This creates private inbox messages and a private push outbox for future status changes. It does not backfill historical messages or change any order status. Customers only read their own inbox. The order-updates preference governs new notifications and is rechecked immediately before a push send. Signing out unregisters the phone token. Turning notifications off also unregisters it.

The app displays a bell with an unread dot, saved messages, and a mark-read action. While open, it refreshes every 30 seconds and when resumed. Configured FCM messages also trigger an immediate refresh. Tapping a push opens the updates inbox; an inbox item opens Account/Orders. No push is sent by the browser preview.

## Firebase Android setup

1. Create a Firebase project and register an Android app with package `com.zibaexpress.zibaexpress`.
2. Download its **google-services.json** public app configuration. Do not download or share a service account key in chat.
3. From the mobile folder in PowerShell 7, run:

```powershell
./scripts/configure-firebase.ps1 -GoogleServicesFile 'C:/path/to/google-services.json'
```

The helper validates the package name, adds public Firebase values to ignored `config/supabase.local.json`, and generates ignored standard Android Firebase resources. Existing VS Code launch configurations already read that file. No Firebase service account credential belongs in the mobile application. Stop and rebuild Android, grant the notification permission when requested, then sign in. Enable Windows Developer Mode if Flutter reports plugin symlink support is missing.

## Deploy server sender

Use the Supabase CLI in a trusted local terminal:

```text
supabase functions deploy send-order-updates --project-ref jtazrroeztbjuximnjaw
```

Keep gateway JWT verification enabled. The scheduler supplies the project's legacy anon JWT in its Authorization header. The function also rejects every request without the dedicated `x-worker-secret` header. In Supabase Edge Function secrets, configure a long random `ORDER_PUSH_WORKER_SECRET` and `FIREBASE_SERVICE_ACCOUNT` containing the Firebase project's service-account JSON. Keep both server-side; do not paste them into chat or commit them. Supabase supplies `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to the worker runtime.

Create a Supabase Cron HTTP POST job every minute to:
`https://jtazrroeztbjuximnjaw.supabase.co/functions/v1/send-order-updates`
with `Content-Type: application/json`, `Authorization: Bearer <project legacy anon JWT>`, `x-worker-secret: <the same private worker secret>`, body `{}`. The hosted job reads the worker secret from Supabase Vault.

The worker only processes database-generated jobs; caller-supplied recipients and messages are ignored. Atomic leases prevent concurrent batches. Transient failures retry with bounded backoff, up to six attempts; expired device tokens are removed. Delivery is at-least-once; the notification ID is the Android notification tag to replace retries. Inspect `push_outbox.last_error` and `sent_at` with an admin account if needed. With no registered device, the inbox remains the delivery record and no stale push is sent later.

## Verification still required

After setup, change one test order's status through the admin workflow. Verify one inbox update, one background Android notification, tapping it, opt-out, sign-out and a second account. A force-stopped Android app can require reopening before delivery resumes; also check OS battery restrictions. iPhone requires separate APNs configuration and a Mac build.

References: https://firebase.google.com/docs/flutter/setup and https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages

## Hosted setup verified — 1 November 2026

Database migrations and sender deployed. Firebase service-account secret configured. Authenticated sender test returned HTTP 200 with zero pending messages. The every-minute Cron job is active, with gateway JWT verification enabled. No Android devices were registered at verification time; physical-device delivery remains to be tested.

