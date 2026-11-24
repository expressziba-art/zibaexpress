# ZibaExpress

An original commerce implementation for Kurdistan and Iraq: Flutter customer application, Next.js administration studio and Supabase/PostgreSQL backend.

**Status: development foundation, not a production launch.** The core shopping flow is implemented. Hosted Supabase configuration and live verification are pending; payment integration and app-store release remain pending. Seed products and dashboard preview orders are explicitly fictional. The supplied request ended mid-sentence at “Never trust values submitted”; no missing requirements have been assumed.

## Project layout

| Directory | Purpose |
| --- | --- |
| `mobile/` | Flutter, Riverpod, GoRouter, Supabase Auth; English/Arabic/Sorani UI |
| `admin/` | Next.js App Router, strict TypeScript, Tailwind 4; database-enforced administrator access |
| `supabase/` | Schema, constraints, RLS policies, catalog/checkout/status RPCs, storage rules and local fixtures |
| `tests/` | Executable PostgreSQL integration tests using PGlite and the actual migration |
| `brand/` | Original vector icon concept |
| `docs/` | Architecture, verification evidence and remaining release work |

## Local backend

Install a current stable Supabase CLI and Docker, then run from this directory:

```sh
supabase start
supabase db reset
supabase status
```

`db reset` destroys the local development database. Do not use it against a database with valuable data. Seed delivery fees are examples, not business-approved rates. Seed products intentionally use neutral image placeholders until licensed photography is uploaded.

Create an account through the app or Supabase Auth. To authorize the first administrator, run the following in the **trusted Supabase SQL editor**, substituting that Auth user's UUID:

```sql
insert into public.user_roles(user_id,role)
values ('REPLACE_WITH_AUTH_USER_UUID','admin')
on conflict(user_id) do update set role='admin';
```

Customers cannot assign roles through the API. The applications use only a publishable key, never a service role key.

## Administration studio

Requirements: Node.js 20.9+ and pnpm. The committed lockfile records the versions installed and built for this delivery.

```sh
cd admin
pnpm install --frozen-lockfile
# Copy .env.example to .env.local and set your local URL and publishable key.
pnpm dev
```

Open `http://localhost:3000`. Sign in as the administrator. `http://localhost:3000/?demo=1` is a clearly marked design preview with sample orders; it never bypasses database permissions or writes live records.

Products begin as drafts. Add variants with independent SKUs, integer IQD prices and stock, then publish the product. Edit records and set `active=false` to archive them. Uploaded JPEG/PNG/WebP files are restricted to 5 MB in both the browser and storage configuration. The product UUID is shown in the product table for reference fields. Date fields use ISO 8601 timestamps including timezone. Marketing templates contain example campaign dates; change them for real campaigns.

Overview metrics summarize the latest 200 orders in the selected period, not all-time business totals. Delivered COD orders count toward displayed sales; this is an operational measure, not accounting reconciliation.

## Flutter customer app

To explore the customer interface without a backend, run `flutter run -d web-server --web-port 3001 -t lib/demo.dart` and open `http://localhost:3001`. This mode uses sample products and local cart/favorites. Product details include independent sample variants and a sold-out option. Checkout offers delivery form validation, a totals review, and an explicitly simulated confirmation; it submits no order, sends no delivery details, and leaves the cart intact. Use **Use sample details** rather than entering personal information. Sign-in and real orders are disabled. Production entry point remains `lib/main.dart`.

Use a current stable Flutter SDK (Dart 3.10 or newer). From `mobile/`:

```sh
flutter pub get
flutter run --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLIC_KEY
```

Android, iOS and web platform projects are included. The generated application IDs and launcher icons are development defaults; select final identifiers, signing and branded launcher assets before release. For an Android emulator, use `http://10.0.2.2:54321` instead of `127.0.0.1`. A real device needs a reachable development backend. Release builds must use HTTPS and the production URL.

The checkout requires sign-in; browsing does not. Guests retain a local cart; on sign-in it merges missing variants into the server cart. Existing server quantities win during that merge. Signed-in carts and favorites have database persistence. Cart display prices are estimates; checkout always recalculates on the server. The client persists the checkout request key before sending and reuses it after network failure or restart. Database validation failures unlock the form for correction.

In customer preview mode, **Account** opens a sample account hub with profile editing, an address book, default-address selection, notification preference toggles and two fictional tracking timelines. These account changes are held in memory and reset when the app restarts; no profile, address or notification preference is sent to a backend. Use fictional details only. The connected launch supports authenticated profile editing, persistent addresses/default selection, preferences and real order history. Checkout supports saved/default address selection and new addresses; live order submission verification remains pending. See `docs/CONNECT-SUPABASE.md` for setup; hosted verification is still pending.

Enable email confirmation in production and configure SMTP, reset-password redirect URLs and Android/iOS deep links. The source initiates password-reset emails; the final new-password screen and recovery routing remain release work.

## Checks

```sh
# Root: actual PostgreSQL behavior, using a Supabase schema harness
pnpm install --frozen-lockfile
pnpm test

cd admin
pnpm typecheck
pnpm build

cd ../mobile
flutter analyze
flutter test
```

See `docs/VERIFICATION.md` for what was actually run, and `docs/RELEASE-PLAN.md` for requirements still pending. The PGlite harness does not replace integration tests against an actual Supabase deployment or multi-connection concurrency tests.

## Design and dependencies

Purple `#6528D7`, coral `#FF654F`, soft white `#F8F9FC`, charcoal `#171923`. Flutter uses Material 3, directional layout and the platform's multilingual font fallback. Sorani application text is translated; framework-provided controls currently use Arabic labels because Flutter has no built-in Sorani localization. Custom delegates preserve RTL and avoid unsupported-locale errors. Admin tokens are centralized in `admin/app/styles.css`; the vector concept is in `brand/icon.svg`. Human review of all Arabic/Sorani translations, complete Sorani framework labels and a bundled licensed multilingual typeface remain necessary.

Package choices were checked against primary documentation before installation: [Flutter Riverpod](https://pub.dev/packages/flutter_riverpod), [GoRouter](https://pub.dev/packages/go_router), [Supabase Flutter](https://pub.dev/packages/supabase_flutter), [Shared Preferences](https://pub.dev/packages/shared_preferences), [Next.js installation](https://nextjs.org/docs/app/getting-started/installation), [Supabase RLS](https://supabase.com/docs/guides/database/postgres/row-level-security), and [database functions](https://supabase.com/docs/guides/database/functions). Stable package ranges and lockfiles are used; platform-specific compilation still needs the release checks described above.

## Catalog search and condition
Apply migrations through 202611020002_catalog_search.sql before running the updated customer app. Products support a searchable brand (up to 100 characters) and condition: unspecified, new, used or refurbished. Existing unknown conditions stay unspecified. Set these in Admin > Products > Edit product. Customer filters remain hidden until a category is chosen. Search matches separate words across all translated names, brand and keywords; price/availability select an eligible active variant. The original catalog RPC remains available to older clients.

## Customer appearance
Open Profile > App settings > Appearance (or the account page's settings gear before sign-in). Choose Ziba Purple, Ocean Blue, Fresh Teal, Rose or Midnight. The color preference is stored on this device and applies across sign-ins; Midnight is a color palette, not a dark mode. No backend migration is required.

## Gifts and offers
Apply 202611020003_customer_offers.sql. The customer header gift icon opens /offers, with published gifts and public discount codes. Admin Marketing > Gifts manages announcements and conditions; Marketing > Discount codes controls Show in customer Gifts & Offers. Existing codes stay private by default. Gifts are informational campaigns, not automatic checkout gifts or claim fulfillment. Offers refresh on resume, every minute while open, and manually.

## Discount usage limits
Apply 202611020004_coupon_limits.sql. Admin Marketing > Discount codes supports One use per customer and optional Maximum total redemptions, plus usage totals. Only committed orders consume uses; review does not reserve usage and retries count once. Cancellations/refunds retain usage. Historical uses for existing codes are backfilled. Existing codes remain unlimited until configured; newly created admin codes default to once per customer. The server enforces limits for older app builds too.
