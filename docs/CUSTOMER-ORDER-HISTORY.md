# Customer order history

My orders opens with Active, alongside Past orders and Archived. Each view has product/order-number search and pages of 20 orders, newest first.

Active includes unfinished orders, deliveries inside the 24-hour return window, and orders with an unresolved return. Finished deliveries outside that window, cancelled orders and refunded orders move into Past automatically. Missing delivery timestamps keep an order active until corrected.

Customers can archive finished orders from their menu and restore them later. Archiving is a private customer preference: it preserves order details, receipts, inventory and return history. It does not mark delivery or complete a refund. A reopened return brings the order back into Active even if previously archived.

Apply `202611030003_customer_order_history.sql` before using the updated customer app. Ownership is checked by the RPCs; direct archive writes are blocked. Search and pagination cover all retained orders, beyond the former latest-50 list.

Validation: 52 database/admin tests passed, Flutter analyze reported no issues, and the release web build completed on 2026-11-03. Database tests cover private access, return-window boundaries, restoration, reopened returns, search and multi-page history. Physical-device verification remains separate from the web preview.
