# Architecture and invariants

## Boundaries

Flutter and Next.js use the public Supabase API with the current user's JWT. RLS is the authorization boundary. Hiding admin controls is only presentation. `user_roles` is separate from editable profiles, and no client policy can write roles.

Catalog requests use the invoker-rights `catalog` function, so active-product visibility also applies to searches. Queries return 20 products per page and cap page offsets. JSON localized names retain the same product identity across languages. Search is substring-based across localized names and keywords, backed by a trigram index. Server-side category, price and availability arguments are available; only category, availability and sorting have mobile controls in this iteration.

## Checkout

1. Require an authenticated user and a UUID request key.
2. Validate a nonempty array of at most 50 unique variants, each with quantity 1–99.
3. Serialize checkout requests by customer using a transaction-scoped advisory lock.
4. Replay an existing request only when its full input matches. Reusing a key with different input is an error.
5. Enforce a basic successful-order rate limit of 10 per customer per hour.
6. Load the customer's own address and lock its enabled delivery zone.
7. Lock inventory rows in deterministic UUID order, and product rows for share. Reject inactive products, inactive variants and insufficient stock.
8. Calculate prices and percent discounts as integer IQD. No financial floats or client prices enter this calculation. IQD uses whole dinars in this version; adding USD requires an explicit currency/exponent migration.
9. Atomically create the order, immutable item/address snapshots and initial status history, deduct inventory and remove purchased persistent-cart lines.

Function execution is revoked from PUBLIC/anon. `SECURITY DEFINER` routines have an empty search path and fully qualified application objects. SQL input is parameterized. Invalid checkout attempts roll back as one statement. The order idempotency constraint additionally enforces uniqueness by customer and request key.

The current RPC has no separate quote/accept-price phase. Displayed cart prices may change before placement. A server quote confirmation step is release work before live sales. A lost response can be recovered by replaying the persisted request or viewing order history.

## Inventory and order state

Inventory currently lives on `product_variants`; there is no separate warehouse/ledger system. Safe deduction and restoration happen in database transactions. The admin status function checks explicit transitions, locks the order, and restores inventory once when cancellation or return becomes final. Repeating the same status is a no-op. Customers have no order write policy.

Returned inventory is assumed sellable when the admin records a return. A separate inspection/restock workflow is required if this assumption does not match business operations. `refunded` is an administrative status, not a payment transaction.

## Administration

Authenticated administrators can manage catalog and marketing resources under RLS. Status mutations go through a dedicated RPC, not generic order updates. Catalog/configuration mutations and status changes create audit records. Orders retain product names, selected attributes, unit prices and addresses even when current catalog data changes. Archive products rather than deleting historical variants referenced by orders.

The dashboard currently limits orders/products to 200 and configuration records to 100. This is explicitly shown in the UI. Business-scale reporting requires aggregate RPCs and cursor-based management pages. Admin UI is currently English; customer UI supports three languages.

## Future sellers and payments

`products.seller_id` is a reserved field, not an enabled marketplace. Before onboarding sellers, introduce a sellers table, membership roles, ownership policies, settlement and split fulfillment. Never treat that nullable field as authorization.

Only COD is currently accepted by a database constraint. Gateways need server-created payment intents, signed webhook verification, a payment ledger and explicit reconciliation before accepting additional methods. Client-supplied paid flags must never change order/payment state.
