# Confirmed customer return policy

Return any product for any reason within 24 hours of receiving it.

Confirmed by the owner on 31 October 2026. Applies to all products. This wording is shown on product details, checkout review and receipts. No return-shipping charges, refund timing or extra eligibility conditions have been invented. Return-request submission is implemented by the customer returns migration. Customers can submit an optional reason for their own delivered order. The server uses the first recorded delivered timestamp as receipt time and enforces a strictly less than 24-hour window. Operators must record delivery when the customer actually receives the order. Missing/future timestamps fail closed.

One request per order; retries return the same request even after the deadline. Requests do not automatically change order status, deduct/restock inventory or issue refunds. Customers can read their own status but cannot approve/refund requests. Staff processing remains manual; no push/email worker has been added.

Apply only `supabase/migrations/202610310002_customer_returns.sql` to the existing hosted project. Do not rerun bootstrap.sql on it. Refresh Account > Orders, expand an order marked delivered and choose Request a return. The original test order remains unchanged by this implementation.
