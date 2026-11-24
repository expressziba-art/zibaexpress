# Earnings and seller wallet

Open **Profile → Earnings & wallet**, or use the wallet shortcut on the business dashboard. The screen follows the seller's selected theme and Kurdish, Arabic or English language.

## Accounting

- All amounts are whole IQD. Commission is stored in basis points (100 = 1%).
- Admin **Wallets → Seller charge settings** controls commission and a fixed seller shipping charge per seller per order. Both start at zero.
- New order items capture seller ownership and the order's charge settings. Changing products or settings later does not change those snapshots. Orders that predate this feature start with zero seller charges.
- Coupon discounts are allocated proportionally across sellers and platform-owned items, with the rounding remainder assigned to the final group. Commission applies after the allocated discount. Customer delivery fees are excluded from seller earnings.
- Pending amounts include uncompleted orders and are estimates. Only an admin settlement posts available funds.
- Settlement requires a delivered order, a recorded delivery timestamp more than 24 hours ago, no unresolved return, and a COD receipt matching the entire customer order total including delivery. Mixed-seller orders share the COD receipt and settle separately.
- A full-order return/refund reverses an existing settlement and all its deductions once. If that reversal would overdraw pending withdrawals, outstanding requests are cancelled. Already paid withdrawals can leave a negative balance that offsets future settlements.
- A withdrawal reserves funds immediately. Rejection releases the reservation; marking paid consumes it without deducting twice. Submission retries reuse an idempotency key. Seller advisory locks serialize balance changes. Actual bank transfers are performed externally by the admin.

## Statements

Download CSV from the wallet's download icon. Choose all time, 30 days or 90 days. The statement identifies current available funds separately from posted transactions, withdrawals and pending estimates. Web uses a browser download; Android uses the system Save dialog after rebuilding the app.

## Verification (9 November 2026)

- Migration `202611090001_seller_wallet.sql` applied to the existing Supabase project.
- `work/seller-wallet-check.sql` passed in a transaction that rolled back every test record. Covers frozen rates, exact COD amounts, 24-hour/return holds, seller isolation, duplicate settlement/payout guards, withdrawal reservation/rejection, and refund reversal.
- Flutter web compilation and admin TypeScript checks passed. Dart analysis reports existing/informational brace-style lints, with no errors or warnings.
- Live seller wallet and admin charge settings loaded successfully. Both charges confirmed zero. CSV downloaded and its contents checked.
- Android native statement-save handler is implemented; installation and physical-device statement saving have not been verified in this change.
