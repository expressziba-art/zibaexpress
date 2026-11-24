# Seller professionalization — progress

## Implemented in this stage
- Attention panel above dashboard metrics: orders, rejected submissions, low stock, unanswered questions.
- Rejected-product and low-stock actions open filtered views.
- Local, per-account/per-product draft recovery (text, settings, uploaded media references, variants). Does not preserve unuploaded media bytes.
- Duplicate-save guard in product editor.
- Order preparation timeline and payment method.
- Attention widget tests: actions, failed questions, small Arabic screen with large text.

## Live setup still required
- DONE: Applied supabase/migrations/202611180001_seller_notifications.sql on 2026-11-18. Supabase SQL Editor returned Success. No rows returned.
- Allow com.zibaexpress.sellers://auth/callback in Supabase auth redirect URLs; validate reset emails on Android.
- Seller push notification registration/server dispatch is not implemented. Existing bell is in-app polling.

## Remaining stages (authorized)
- Failed upload retry/progress and buyer-style product preview; test local draft restore on phone.
- Pickup deadline attention items and precise order action routing.
- Store logo upload, opening hours, pickup address, holiday mode including server checkout enforcement and buyer visibility.
- Business insights using package-level delivery/refund data; no fabricated visit metrics.
- Consistent loading/error/empty states and RTL/theme/accessibility audit.
- Full live workflow test with test-only accounts/orders, followed by phone acceptance.

Do not describe all seven requested stages as complete.


## Seller UI polish — 2026-11-18
Implemented responsive home grids (2 phone columns; up to 6), product preview with swipe/zoom and fixed edit action, loading placeholders, reduced-motion-aware image fades, home/product scroll keys, root Android Back guard (Home then double Back to exit), shared control shapes/touch sizing, and product save feedback.
12 Flutter tests pass, including small-screen enlarged Arabic cards and Back handling.
Product management remains a list for bulk selection; home uses the responsive grid. Full all-screen accessibility/empty-state audit and native device visual verification remain pending. Phone disconnected at build time.

## Upload recovery — 2026-11-18
Failed media uploads retain bytes and the same object path while the editor stays open. Retry recognizes a stored object after a lost response; concurrent taps and duplicate attachments are guarded. Unfinished uploads block submission and can be removed. Local draft storage failures can retry. 15 Flutter tests pass; debug Android APK built with real Supabase config. Unuploaded bytes do not survive app termination. Seller Firebase Android configuration is absent; closed-app push still pending.

## Seller Firebase integration — 2026-11-18
Validated supplied google-services configuration includes com.zibaexpress.zibaexpress_sellers. Android Firebase messaging wired, approved-store dashboard initializes push without blocking login, notification taps open targeted inbox item. 15 regression tests pass. Migration 202611180002_seller_push.sql and send-seller-updates worker remain UNDEPLOYED; scheduler required. End-to-end push not yet verified.

## Pickup reminders — 2026-11-19
Dashboard shows pending pickup requests from processing orders, actual scheduled times in Iraq time, overdue collection styling, per-order navigation, minute/resume refresh and retry state. Collected pickups excluded. No new database deployment required. 16 Flutter tests pass. Seller push manually deployed and user confirmed phone delivery before this stage.

## Reliability and store settings — 2026-11-19
- Store settings: private pickup address, public opening-hours text in Iraq time, logo upload/URL, holiday toggle. Pickup requests prefill saved address.
- Buyer attribution/shop displays holiday state; shop displays hours/logo. Database order-item guard serializes store availability checks against holiday changes and blocks purchases from paused/unapproved stores.
- Migration 202611190001_seller_store_settings.sql: user reported Success; public_shops select of new fields verified HTTP 200.
- 18 seller Flutter tests pass, including recovery validation and bounded startup; buyer public-shop test passes.
- Database regression suite covers holiday checkout rejection, reopening, ownership/privacy, last-unit stock, idempotent checkout retry, snapshotted fees and zero withdrawable funds before settlement; existing split-package/return tests pass.
- Wallet and logistics reads now have 20-second timeout and overlap guards.
- Seller Android settings build installed. Buyer build compiled; final installation result tracked in chat.
- Remaining external acceptance: live seller password reset via correct redirect; true concurrent checkout under independent PostgreSQL sessions (local PGlite tests are sequential); complete human phone flow including RTL/large text, offline uploads, pickup, refund and payout. Do not label those verified.
- Public opening hours are informational text, not automatic business-hour checkout restrictions.

Final install: updated buyer and seller APKs both installed successfully on connected Android phone, preserving data. Final seller suite 18/18 passed. SQL suite additionally verifies duplicate settlement rejection, idempotent withdrawal requests, and prevention of withdrawals above available funds. Live reset redirect confirmation remains pending; no live payout or real order mutation performed.

## Seller inbox — 2026-11-19
- Seller Messages groups existing question/reply history by buyer and product; search, unread filter, message badge, related product editor, quick replies, send guards and retry-preserved input.
- Conversation refresh every 15s; inbox/badge every 30s. Seller push opens matching conversation using existing question notification target.
- Private seller reply images in conversation-photos, short-lived signed URLs; buyer can view and zoom replies. Existing support routing for pickup/delivery/refund remains unchanged. Buyer uploads and unrestricted multi-message chat are not implemented: this extends the existing buyer-question/seller-answer workflow, with follow-up questions grouped in the same thread.
- Migration 202611190002_seller_inbox.sql applied by user, reported Success.
- Local SQL tests pass ownership, read marking, image-path validation, duplicate reply rejection. Existing 18 seller tests and 5 buyer navigation/shop tests pass. Android seller/buyer builds succeed (install outcomes in chat).

## Two-way product chat — 2026-11-19 (deployment pending)
- Added shared ziba_chat Flutter package used by buyer and seller apps: multi-message conversations, private JPG/PNG/WebP attachments, sent/read indicators, safe same-ID retries, duplicate-tap guards, polling, and reporting.
- Existing seller question/answer history is backfilled by 202611190003_product_chat.sql; legacy client writes are mirrored. Order delivery/refund help remains routed to ZibaExpress.
- Seller notification targets now resolve conversation IDs (and legacy question IDs). Buyer inbox merges product chat and existing platform help; buyer notification route opens /chat/:id.
- Admin Buyer Help includes reported messages and private attachment previews, with Mark reviewed. Notification settings include Seller messages.
- Updated send-order-updates worker supports conversation_id payload and omits null order IDs; deployment required. Seller worker does not need changes.
- Validation: 20 seller tests, 6 targeted buyer tests, 7 combined push tests passed. SQL regression suite includes RLS message/attachment ownership, idempotent retries, read receipts, reports, suspension, and push queuing. Admin typecheck passed.
- New SQL migration and updated buyer push worker NOT yet confirmed deployed. Android builds in progress. Do not install updated clients before database migration succeeds.
- Draft text/photo bytes and retry IDs currently survive failed sends only while conversation remains open; no persisted offline outbox. Chat refresh uses 8-second polling, not socket realtime. Native end-to-end two-account/photo/push acceptance remains unverified.

Both Android debug APKs built successfully with real configuration. Not installed: awaiting live migration confirmation. Buyer push worker still requires redeployment.
