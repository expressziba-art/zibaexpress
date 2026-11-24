# Verification record · 29 October 2026

## Passed

| Check | Evidence / coverage |
| --- | --- |
| `pnpm test` | 14 PostgreSQL integration tests using PGlite 0.5.12; both migrations and the seed run without alteration |
| Admin `pnpm build` | Next.js 16.4.3 production bundle and TypeScript check passed |
| `flutter analyze` | No issues found on Flutter 3.47.8 / Dart 3.13.7 |
| `flutter test` | 29 passing tests covering customer flows, layouts, account forms/state and public backend configuration validation |
| `flutter build web` | Release web compilation passed; Wasm dry-run also succeeded |
| Browser check | Opened dashboard sample preview, filtered delivered orders, verified product create form and returned to overview |

Database tests cover anonymous/public catalog access, private-order access denial, authoritative totals, one-time stock deduction, idempotent replay, changed-request rejection, quantity/stock validation, customer isolation, forbidden role/status/stock changes, admin transition rules, one-time restocking, coupons, rollback on invalid coupons, archived products, null/duplicate carts, Arabic search, price bounds and pagination.

The web compiler reported a missing optional Cupertino icon font reference. The application uses Material icons, which were included successfully. Add and verify a Cupertino icon asset before introducing Cupertino icon widgets.

## Limits

- No live Supabase project or production credentials were available. The database harness supplies minimal Auth/Storage schemas; it does not exercise the real Auth or Storage HTTP services.
- PGlite runs one connection. Multi-connection stock races and real PostgreSQL advisory-lock contention remain untested.
- Android/iOS project sources are included, but no APK, IPA, device test, signing or store submission was performed.
- The web bundle was compiled without backend environment values. Opening that bundle displays setup instructions until it is rebuilt with public Supabase configuration.
- Browser verification used clearly marked fictional dashboard data. No real order or customer record was created or modified.
- The customer preview was restyled from the supplied `zibaexpress-preview.html`: purple gradient hero, coral wordmark/actions, benefit cards, category tiles and pastel product visuals. Phone-width screenshots and the Shop now scroll action were verified in the browser. Demo products match the supplied HTML; live catalog photos remain database-driven.
- Customer polish adds a sticky product purchase bar, independent sample variants including a sold-out option, stock-aware cart controls, and delivery/review/sample-confirmation screens. The 18-test Flutter suite covers these new flows without requiring a backend or submitting an order.
- Native-language review, assistive-technology checks and low-bandwidth performance testing remain pending.

Pinned dependency resolutions are recorded in `pnpm-lock.yaml`, `admin/pnpm-lock.yaml` and `mobile/pubspec.lock`. Tooling downloads and runtime caches are outside the deliverable source archive. A new Git repository was initialized on branch `main`; there is no remote or initial commit.

## Customer backend preparation

Authenticated profile, address/default selection, notification preferences and order history are wired locally. Database tests additionally cover address ownership/default behavior and profile constraints. No hosted project configuration has been supplied or remote migration applied. Real Auth, persistence across sessions and hosted RLS checks remain pending. See CONNECT-SUPABASE.md.

## Order review

15 database tests pass, including authoritative quote totals, no inventory mutation during review, stale quote rejection, ownership checks and idempotent reviewed submission. Flutter analysis passes. Hosted checkout review requires applying 202610310001_checkout_review.sql; no hosted order has been placed.

## Receipt and tracking polish

32 Flutter tests pass, including phone receipts in English, Arabic and Sorani and terminal-status history checks. Analyzer passes. Live Sorani order receipt was visually checked against the saved test order. No additional order was submitted.

## Browsing filters

34 Flutter tests pass. Added composed price/stock/search/sort checks and empty-search/reset recovery. Phone and desktop storefront checks pass in English, Arabic and Sorani. Price bounds are sent to the existing catalog RPC before pagination; query cache identity includes price bounds. Live catalog uses actual product images where configured; the test item retains its placeholder.

## Customer return requests

39 Flutter tests and 17 database tests pass. Return tests cover optional reasons, localized submission/status, expired-window feedback, undelivered order UI, own-order authorization, anonymous denial, missing delivery time, 24-hour boundary, duplicate submissions and no inventory mutation. Hosted migration and live return submission remain pending.

## Return relation crash fix

PostgREST embeds the unique return_requests.order_id relation as an object. Return UI accepts object, array and null forms. 41 Flutter tests pass, including regression cases for persisted requests. Live order ZE-1 now renders its saved Request submitted status without crashing. No duplicate return was submitted.

## Customer visual polish

Shared Material theme standardizes typography, fields, buttons, cards and navigation. Checkout/review/confirmation content is constrained on larger displays, with a 480px sign-in layout. Product photography uses containment and padding. Hero and benefits use consistent vector icons. Removed unreachable legacy signed-in UI from account.dart; authenticated routing remains LiveAccountHub. 42 Flutter tests pass across supported languages and layout checks. Browser storefront and authenticated account were visually reviewed. Physical Android launch remains blocked until NDK 28.2.13676358 is installed; no native-device validation is claimed.

## Compact advertisements and categories

46 Flutter tests pass, including carousel rotation, pause, category navigation and phone layouts in English, Arabic and Sorani. Flutter analyzer reports no issues. Banner uses existing scheduled active banner rows; compact category icons replace large tiles. Browser storefront visually reviewed after hot restart.

## Product card spacing

Product grid now adapts from two to five columns with equal card dimensions, square photo canvases, two-line title slots and aligned price/button rows. Removed repetitive category labels from each card. 49 Flutter tests pass, including equal card/photo geometry and overflow checks at 320px, 390px and 1200px in English, Arabic and Sorani. Analyzer reports no issues; web release build succeeds.

## Order updates, loading recovery and device-layout checks (2026-11-01)

59 Flutter tests pass; analyzer has no issues. 22 database tests and 2 sender boundary/security tests pass. Web release build passes (standard Cupertino font warning remains). Added a private order-status inbox, read RPC, user preference enforcement, server-only token registry and leased push outbox. FCM client is Android-only and gated on valid local public configuration. Sender uses server-held service-account authorization and rejects missing/incorrect worker secrets. Actual Firebase delivery is not validated: Firebase project setup, local app config, hosted SQL, worker deployment and scheduling remain required.

Catalog loading uses static placeholders; catalog/product/account/inbox failures offer a connection hint and retry. Favorites and inbox have clearer empty states. Tests simulate a ten-second catalog delay, offline failure and successful manual retry. Inbox checks cover English/Arabic/Sorani at 320px with 1.3 text scaling; storefront checks cover 320/390/1200px. System Back tests cover Account, Notifications, Product and Checkout. Physical Android testing was not completed: ADB from this environment fails to create its profile directory. Flutter pub downloaded Firebase dependencies but reported that Windows plugin symlinks require Developer Mode. The user's existing VS Code device session should be used for physical tests after setup.

## Separate admin product/order management — 1 November 2026

Production Next.js build and TypeScript check pass. Five management validation tests and all 22 database tests pass. Production browser verified product SKU search, preselected variant editor, optional earlier price, localized product/category fields, blocked preview writes, order search/detail modal, and signed-out authorization gate. At 390px, no document-level horizontal overflow was observed; browser error/warning log was empty. Live admin mutations await the user's designated administrator account. See ADMIN-QUICKSTART.md.

Customer physical-phone follow-up: user confirmed background push receipt and opening the updates inbox, Arabic/Kurdish layout and Android Back checks, restored internet recovery, and full shopping/return flow. Hosted opt-out test confirmed no notification creation and token removal.


## Product creation regression — 1 November 2026

Reproduced a live duplicate products_slug_key error from the shared new-product default. New draft forms now generate unique slugs and variant SKUs, require the administrator to enter a name and selling price, and immediately open the initial variant editor after the draft saves. New drafts cannot be published before price setup. Duplicate slug/SKU messages now explain how to recover. Seven management regression tests and the production build/type check pass. Through the signed-in admin UI, created TEST — Admin creation check (hidden), saved price 15,000 IQD, earlier price 20,000 IQD and stock 2, and verified persistence after Refresh. It remains unpublished. No customer-visible listing was published for this test.


## Banner gradients and left-side artwork — 1 November 2026

Added six named gradient presets to the admin and Flutter carousel, optional left-aligned artwork via existing image_url, live admin previews, banner uploads, and date/preset/URL validation. The hosted gradient column and constraint were applied successfully; no access policy changes were made. Saved an inactive TEST — Banner styles (hidden) campaign with Ocean gradient and image URL, then refreshed and reopened it to verify persistence. Existing live campaigns were not modified by the agent. Also clear stale resource rows when switching admin sections.

63 Flutter tests, 23 database tests and 8 admin tests pass. New 320px / text-scale 1.3 widget tests verify physical-left image placement and no English/Arabic/Sorani overflow. Flutter banner analyzer has no issues; admin production/type build and Flutter web release build succeed. The existing Cupertino font build warning remains. Android source is updated; the physical-phone app needs hot restart/rebuild to show this change.


## Banner update propagation — 1 November 2026

The customer storefront previously cached banner data indefinitely until pull-to-refresh. It now refreshes campaigns every 15 seconds while the home storefront is active and on app resume. Previous campaigns remain visible during a refresh or transient error. Polling stops on disposal and skips background/other-tab periods. The new widget regression verifies Ocean-to-Sunset changes after a delayed refresh without a purple flash, no refresh while paused, and reload on resume. All 18 focused banner/storefront checks pass; web release build succeeds. The running customer web app was refreshed and the administrator's saved Sunset gradient was visually verified on its corresponding slide. Native installs must hot-restart/rebuild once to receive this source change.


## Shorter product cards — 1 November 2026

Reduced photo height to a 1.2:1 landscape canvas and tightened title/price/details/button slots. Grid height now uses cardWidth/1.2+126 instead of cardWidth+145, with 10px row gaps. All 17 storefront/customer-flow checks pass across phone/desktop and English/Arabic/Sorani, including equal card dimensions and add-to-cart behavior.


## Customer order cancellation — 1 November 2026

Added Cancel order below placed-order status on the checkout receipt and Account/My orders detail view. A localized confirmation dialog, busy lock, retry feedback and immediate cancelled status are included. Checkout success heading also changes to cancelled. The hosted cancel_customer_order RPC checks authenticated ownership, locks the order and stock, permits only placed status, restores inventory once, and records history/audit data; repeat cancellation is idempotent. Existing status-change notifications apply. 24 database tests and 16 focused cancellation/receipt/customer-flow tests pass. Web release build succeeds; analyzer passes. Hosted migration applied successfully. Browser verified the button on existing placed order ZE-13; no existing live order was cancelled by the agent.



## Return management — 2026-11-01
Database: 25 passed, including admin permissions, direct-write denial, state validation, customer notes, isolation and exactly-once stock restoration. Push worker: 3 passed. Admin unit tests: 8 passed; TypeScript and production build passed. Flutter analyzer: no issues; return widget suite: 11 passed, including collection notes at 320px in English, Arabic and Kurdish. Web release build passed with the existing Cupertino font warning. Hosted migration succeeded; live Returns screen loaded three existing requests and its action dialog. Updated deployed sender source verified; worker health HTTP 200, processed 0. Existing orders were not changed. Physical-phone delivery of a new return status notification remains to be tested by the operator.

Product media management: admin production build and existing 8 validation tests passed; database suite 26 passed including gallery permissions/visibility; Flutter analyzer and release web build passed. Browser verified live gallery loading and the customer preview with current/earlier price and stock. Upload and main-image switching still require operator acceptance testing with their chosen photos. No live product data was changed during verification.

Discount-code verification: 36 admin/database tests passed, Flutter analyzer clean, admin and Flutter web release builds passed. Live admin created ZIBATEST10 and checkout accepted lowercase input; review showed subtotal 20,200 IQD, discount 2,020, delivery 5,000, total 23,180. No order placed. Covered disabled, future, expired and below-minimum rejection in database tests.

Return visibility fix: return decision and public customer note now appear on the collapsed My orders row as well as in details; refresh preserves expansion state with order keys. Opening a customer notification invalidates order data. Added Refresh orders action. Analyzer clean and all 17 return tests pass, including approved/rejected note visibility and note changes in en/ar/ckb.

Individual order details: My orders rows and customer order notifications now open /order/:id. The screen fetches only that order, filters by the authenticated user and uses existing RLS. Refresh and foreground polling update the individual record. Customer notes are red in the row summary and receipt. Analyzer clean; 18 order-detail/return tests passed, including single-order query selection and red note rendering.

App launcher icon: owner-supplied zibaExpress_original_transparent_1024.png selected. Android density icons and adaptive foreground/background generated; all iPhone/iPad/App Store icon slots generated without alpha. Web favicon, PWA and maskable icons updated. Verified 24 Android/iOS slots. Android requires a full rebuild/install; hot reload does not update launcher resources. iOS icon assets prepared, not built on Windows.

Low-stock alert verification: TypeScript, production build and 4 notification tests passed. Checked inclusive 5/zero, exclusion of 6 and inactive/unpublished variants, and distinct alert IDs when quantity changes. Browser demo showed low-stock/out-of-stock notifications and clicking opened the correct SKU with its stock. No real inventory changed. Build required precompiling Tailwind CSS in process while temporarily disabling its child-process plugin, then restoring source/config; _not-found output directory was precreated after Windows EPERM. The preview returned HTTP 200.

Delivery management verification: hosted migration succeeded. All 28 database tests and 10 admin validation tests passed. Driver tests cover admin-only writes, private registry, own-order shipment visibility, inactive-driver restrictions, terminal-order locking and no automatic delivery transition. Flutter analyzer reported no issues; Flutter web release and admin production builds passed. New shipment widget tests were added for en/ar/ckb at 320px, but the native test runner exits during startup in this restricted Windows environment (initial attempts reported temporary-directory/socket errors); these tests are not recorded as passed. Browser preview verified the per-order delivery fields. Live assignment and phone-display acceptance testing remain for the operator; no real driver/customer details or fulfillment status were modified.

Catalog search update: hosted 202611020002_catalog_search.sql applied successfully. catalog_v2 matches every search term across translated product names, brand and keywords; filters by explicit condition, price and stock before choosing a variant. Original catalog RPC retained for older installed clients. Admin editor includes searchable brand and condition (unknown remains unspecified). Flutter analyzer and TypeScript pass; admin production and Flutter release web builds pass. All 44 database/admin/notification tests pass, including multiword/Arabic search, condition exclusion, qualifying-variant price/stock selection and unpublished visibility. Browser verified RTX 3080 search, category-only condition menu and admin fields. Flutter native tests still exit during runner startup in this Windows environment; phone acceptance testing remains. No real catalog or inventory values were manually changed.

Home/category redesign: removed the horizontal Home category strip, under-banner service strip and secondary promotional block. Home shows the main banner followed by the newest catalog items. Categories now uses an independently scrolling left category rail with matching product cards on the right; the rail remains physically left in RTL while text retains its language direction. Shared catalog filters and loading/empty/error handling are reused. Category selection resets product pagination; Home clears category filters and sorts newest. Analyzer clean and release web build passed. Added responsive en/ar/ckb sidebar selection assertions to storefront tests; native runner cannot load the suite because its localhost socket is blocked (errno 10057), so these assertions are not recorded as passed.
Browser acceptance: verified Home and sidebar/products at 390px; checked Kurdish RTL at 320px including the long Pet Supplies label, filter wrapping and the empty result state. No browser error logs were recorded during category selection. Evidence: outputs/customer-home-clean.png, outputs/customer-category-sidebar.png and outputs/customer-categories-kurdish-320.png (outside the source archive).

Appearance settings: added Profile > App settings > Appearance, also available from the signed-out account page. Five device-local color palettes (purple, blue, teal, rose, midnight) persist through SharedPreferencesAsync, validate stored theme names and protect an explicit selection from an in-flight initial load. Shared ThemeData and AppPalette update bars, Home/search backgrounds, selected category/filter controls, profile, payment, product, order and inbox accents. Admin banner artwork and the brand wordmark keep their own colors; semantic warning/error colors remain. Flutter analyzer clean and web release build passed. Browser at 390px verified selection, reload persistence, nested Back navigation, signed-out settings entry and blue Home/navigation. Native widget runner remains blocked by localhost socket restrictions; no new native test pass claimed.

Navigation icons: bottom labels are visually hidden with NavigationDestinationLabelBehavior.alwaysHide; translated labels/tooltips remain for accessibility. Replaced outlined icons with filled rounded variants at 26px. Analyzer and web release build passed; browser verified the icon-only bar. Updated the category layout test's icon locator.

Gifts & offers: hosted migration 202611020003_customer_offers.sql applied successfully. Added admin-managed customer_gifts with translated details, optional photo, availability dates and private drafts. Coupon show_in_offers defaults false. Public RPC returns only whitelisted fields for opted-in active/current coupons and published/current gifts; private coupons stay protected by existing RLS. All 46 database/admin/notification tests passed, including private/future/expired/disabled exclusion and customer write denial. Flutter analyzer, TypeScript and web/admin production builds passed (admin build required precreating its Windows-restricted not-found output directory). Browser verified gift shortcut next to bell, connected Kurdish empty state, admin gift fields and coupon publication checkbox. No live gift or discount was published by the agent. Native phone connection had dropped; device launch acceptance remains pending.

Coupon limits: migration 202611020004_coupon_limits.sql applied successfully. Added once_per_customer, optional positive max_uses, private immutable-by-client redemption ledger, historical backfill, admin-only invoker-security aggregate view and order-insert redemption enforcement. Checkout/review keep deterministic inventory-first locking and exclusively lock a coupon before usage checks; order/ledger/inventory commit atomically. All 48 database/admin/notification tests pass, covering non-consuming quotes, same-account reuse, different customers, cap exhaustion after quote, idempotent replay, rejected-order stock preservation, retained cancelled-order usage, historical backfill without duplication, hidden exhausted/used offers and private usage access. Flutter analyzer and both production builds passed. PGlite has one connection; real multi-session contention was not load-tested. No real coupon limits were changed by the agent.
Live admin acceptance: coupon_usage loaded historical values of 1, 1 and 4 redemptions. Opening Edit showed only writable campaign fields plus One use per customer and Maximum total redemptions; aggregate counts were excluded from the editor. Existing caps and visibility settings were not changed.

Recoverable campaign deletion: 202611030001_campaign_deletion.sql applied successfully. Admin Delete calls an admin-only RPC that marks banners/coupons deleted and inactive; Current/Deleted records views expose Restore. Restoring leaves a campaign inactive. Checkout, review, offers, public banner RLS and the mobile banner query exclude deleted campaigns. Coupon usage, receipts and idempotent committed retries remain intact. All 49 database/admin/notification checks passed, including permissions, deleted coupon rejection, stale review rejection, retained usage and explicit reactivation after restoration. Analyzer and both release builds passed.
Browser confirmation recovery: the initial native confirm test unexpectedly marked one inactive banner deleted. It was restored immediately, remained inactive, and Deleted records returned empty. Replaced native window.confirm with a dedicated in-page dialog with focused Cancel and separate Delete action; confirmation errors remain visible in the dialog.
