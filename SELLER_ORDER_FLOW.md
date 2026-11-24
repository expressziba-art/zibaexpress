# Seller-first order flow

Applied migration: `202611090002_seller_first_notifications.sql`.

- Sellers accept and prepare their own items without an admin approval gate.
- Whole-order confirmation/preparation waits for every seller. Platform-owned items require admin coordination.
- Request pickup creates a record in Admin > Delivery. Marking an item ready alone does not submit parcel/address details; the seller must use Request pickup.
- Admin assigns a driver and pickup time, then confirms physical collection.
- After all sellers' parcels are collected, the order moves to shipped. Admin still controls out-for-delivery and delivered.
- Admin order delivery details support an estimated date and a free-text time window in Iraq time.
- Admin > Settings has 18 independently persisted customer notification toggles, enabled by default. They suppress future inbox inserts and therefore their push jobs; they do not remove earlier messages or cancel already queued messages.
- Customer notification preferences still apply.

Validation: rollback SQL checks in `work/seller-first-check.sql` passed against the project before applying the migration, covering acceptance, preparation, duplicate acceptance, notification suppression/re-enabling, ETA, collection, push queuing, and non-admin settings protection. Admin TypeScript passed. Seller web release built successfully. Physical phone delivery of new push messages has not been tested. Push worker deployment was submitted; final deployment result could not be checked after browser access was disabled.

Customer web release also built successfully and copied to the local preview. Both Flutter builds emitted a missing Cupertino font-family warning; no compilation errors. Browser visual validation and physical-device testing remain outstanding.
