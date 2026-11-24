# Remaining work before commercial release

This is an explicit gap inventory against the supplied master prompt, not a claim that all requested features are complete.

## Product and shopping experience

- Replace sample catalog data with verified products, licensed photography, image variants and real delivery/return policies.
- Add curated Featured, New Arrivals, Trending, Best Sellers, Offers and rule-based recommendation sections. Current home shows a paginated catalog and configured campaigns.
- Add recent searches, suggestions, price-range controls and search popular/newest business ranking. Current search has name/keyword matching, category, availability, newest and price sorting.
- Finish ratings, verified-purchase reviews, related products, cached image files and skeletons. Product details now include specifications, independent variants, stock-aware quantity controls and a sticky purchase bar.
- Add archived-product placeholders in the favorites list. Active favorites already use an independent paginated server query.
- Deploy and verify the implemented server quote/review and guarded confirmation step. Add coupon eligibility messages and clear stock-change recovery actions.
- The demo now has a complete delivery/review/sample-confirmation flow with in-memory details and sample delivery fees. It does not submit orders and does not replace the live server quote work above.
- Authenticated profile/address/preference operations and saved address checkout are implemented. Verify cross-customer isolation on hosted Supabase. The preview Account hub already supports in-memory profile editing, address CRUD/default selection, notification toggles and fictional order timelines. Complete password recovery and verified-phone flows.
- Add notification inbox/push delivery, background refresh and customer support routes.
- Split larger mobile presentation modules into feature folders as each feature grows. Introduce generated immutable DTOs when the API surface is stabilized.

## Operations and administration

- Add customer management with least-privilege personal-data access, all requested KPI aggregates and best-seller reporting. Current overview has delivered sales, order count, in-progress orders and low-stock variants.
- Replace capped management queries with pagination and backend search/date filtering.
- Replace UUID reference inputs with relational pickers and add previews/validation for all forms. Add responsive admin translations if required by operators.
- Add multi-image ordering, uploaded-file content inspection, safe re-encoding, upload cleanup and operational inventory audit tools.
- Add end-to-end admin order tests against real Supabase Auth and Storage, MFA and production auth rate-limit configuration.

## Platform and release gates

- Finalize the generated platform projects: select application IDs and branded launcher icons, configure deep links and transport settings, then test Android and iOS release builds with signing.
- Bundle a licensed typeface covering Sorani/Arabic/English. Review translations with native speakers; test RTL on physical devices, screen readers, large text and keyboard navigation.
- Run the migrations and RLS tests on real Supabase. Test overlapping checkouts from separate connections, different-user stock contention, deadlock retries, timeout retries and inventory cancellation/returns.
- Add database backup/restore drills, observability, crash reporting, incident procedures, log retention and secure CI environments.
- Test real low-bandwidth mobile performance, image caching, accessibility contrast, deployment CSP and production error paths.
- Establish actual returns, delivery, data-retention and privacy policies for the business. Configure operational support and COD reconciliation.
- Marketplace seller authorization, international currencies and payment gateways are reserved extensions, not implemented features.

Prioritize a tested single-store COD launch before introducing sellers or payment gateways.
