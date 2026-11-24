# ZibaExpress administration

The separate Next.js dashboard lives in `admin`. The Flutter customer app remains in `mobile`.

## Run locally

Use Node 24 or later for the TypeScript validation tests. From `admin`, install dependencies with the existing lockfile, configure `.env.local` using `.env.example`, then run `npm run dev -- --port 3010` (or the equivalent pnpm command). Only the public Supabase URL and publishable key belong in this file. Never add a service-role or Firebase private key to this application.

Sign-in: `http://127.0.0.1:3010/`. Read-only sample preview: `http://127.0.0.1:3010/?demo=1`. Preview writes are blocked even if a real administrator session exists.

## Administrator access

An existing Supabase Auth user must have `role = 'admin'` in `public.user_roles`. The dashboard checks the signed-in user's role, and database RLS plus the status RPC independently enforce permissions. Choose the owner's exact sign-in email and explicitly confirm the access grant before changing that role. The dashboard cannot promote users. Use the dashboard's separate admin session to sign in; a customer-app session is not reused.

No administrator role was granted during this implementation. Live authenticated mutation testing still requires an authorized account.

## Products

1. Add a product draft: slug, category, names/descriptions in English, Arabic and Sorani, image URL or upload, and featured setting.
2. Add a variant from its row: SKU, current IQD price, optional earlier price, attributes, available stock and active state.
3. Edit the product and enable active to publish. The dashboard requires an active, positively priced variant before publishing.

Archive by clearing active; history is retained. Search by translated name or SKU, or filter by published/draft state. Prices and stock use whole numbers, and earlier price cannot be below current price. Reloaded data appears after successful saves. Product images accept JPEG/PNG/WebP up to 5 MB through the existing products storage bucket.

## Orders

Search order number or customer and filter status. Click an order number for delivery details, items, totals and chronological status history. The overview period defaults to 1 October 2026; the current view loads at most 200 orders and 200 products. Refresh to retrieve new customer activity. This is a capped operational view, not a complete financial report.

Status actions follow the server's allowed fulfillment sequence and ask for confirmation. The existing `set_order_status` RPC writes history/audit records, restores inventory for cancellation/return, and triggers configured customer notifications. Mark delivered only after actual receipt; this starts the 24-hour return window. Refunded records a status; it does not execute a money transfer.

The dashboard's initial focus is products and orders. Existing category, banner/coupon and delivery editors remain available. Dedicated return-request processing is a later phase.

## Verification — 1 November 2026

- Production build and TypeScript checking passed.
- Five management validation tests passed.
- All 22 existing database tests passed, including customer permission isolation, admin transition rules, stock restoration, notification preferences and private push queues.
- Production browser smoke checks passed: SKU search, preselected variant product, optional earlier-price numeric input, preview save blocking, localized product fields/category selection, order search/detail dialog, sign-in gate.
- Narrow-screen check at 390px found no document-level horizontal overflow; order/product tables scroll within their panels.
- Live admin login, product/image mutations, and status changes through the new UI remain unverified pending an authorized administrator account. No live inventory or order statuses were changed in these checks.

### Product creation update
New products receive unique automatic links. Enter the name and details, choose Save draft & set price, then enter price and stock in the editor that opens automatically. Save changes; finally Edit product and enable Published when ready. New variant SKUs are generated uniquely and can be edited. Do not publish the hidden creation-check fixture used for verification.


## Banner styling

Marketing → Banners → Edit / Add record now offers six gradient swatches: Ziba purple, Sunset, Ocean blue, Emerald, Midnight and Rose. An optional image URL or JPEG/PNG/WebP upload appears on the physical left of the customer slide, with copy on the remaining space (including Arabic/Sorani). A live preview shows the selected combination. Existing campaign text, category targeting and start/end schedule remain supported. Images are contained without cropping; transparent PNG artwork works well. To remove artwork, clear image_url. Existing campaigns default to purple. Apply supabase/migrations/202611010003_banner_styles.sql for other databases; it is already applied to the connected project. Rebuild/hot-restart the phone app to load the new renderer, then refresh to retrieve saved campaigns.



## Process returns
Open **Returns**. Search or filter requests, then choose **Manage return**. Reasons appear in red. Notes are visible to the customer. Approve, arrange collection, mark the physically returned product received, then record an already completed refund. Receiving restores stock once. Recording a refund does not transfer money. Timely requests are eligible for any reason; processing later does not invalidate them. Declining requires an explanation.

Previously manually returned/refunded orders need review before processing their older requests; incompatible order states are blocked. Apply migration 202611010005_return_management.sql and deploy the updated send-order-updates function with JWT verification enabled and existing secrets preserved.
## Product photos and preview
In Products, choose **Photos & preview** on a saved product. Add up to eight JPEG/PNG/WebP photos (5 MB each); changes save immediately. Choose **Make main** to change the catalogue image while preserving the former image in the gallery. Remove photo detaches an additional photo from the product; uploaded storage files are retained. The main photo must be replaced before it can be detached. Select a thumbnail and English/Arabic/Kurdish to preview the product. Price/earlier price/stock remain editable through each SKU button; publishing remains in Edit product.

## Discount codes
Marketing → Discount codes lets admins set a code, whole percentage (1–70%), minimum product subtotal in IQD, start/end times and Active. Dates are entered in the admin browser's local time and stored as UTC. Codes are normalised to uppercase. Codes discount products only, not delivery. Customers enter a code at checkout and press Review order; the server checks eligibility and displays the discount before placement. Disable a code to stop new uses. Existing orders retain their recorded totals.

Live acceptance code ZIBATEST10: 10%, minimum 0, active from 2 November to 2 December 2026. Created for testing; disable before launch if not wanted. No redemption limits or single-use rules are implemented.

## Admin order bell
The header bell lists the latest 50 orders, checked every 15 seconds while the dashboard is visible and immediately on returning to it. Orders placed after the first visit (or after Mark all read) count as unread. Read state is stored per signed-in admin in this browser; it is not synchronised across devices. Select a notification to open the matching order filter. This is an in-page inbox, not a closed-browser push notification. Existing RLS protects order access. Build and live inbox/open-order smoke checks passed; a newly placed order should be tested by the operator to verify the live badge.

Order bell update: only unread order notifications appear. Opening one marks that specific order read and removes it; remaining unread orders keep their badge. Mark all read clears the list. Individual read IDs persist per account in this browser across refreshes and polling.

The bell also checks the latest 50 return requests, merges them by creation time with the latest 50 orders, and labels each type. Opening a return alert filters the Returns screen to that order and clears only that alert. Both types share the saved unread cutoff and Mark all read action. Admin production build and all three notification-state tests pass.

## Low-stock alerts
The admin bell checks published products' active variants with stock **5 or fewer**, including zero, every 15 seconds. Alerts show the product/SKU and quantity or Out of stock. Clicking opens that variant's price/stock editor and marks its alert read. A different low-stock quantity creates a new alert; restocking above five removes it on the next check. The overview metric uses the same inclusive threshold and excludes inactive/draft variants. Demo alerts are fictional and cannot save changes.

## Delivery management
Add drivers under Delivery → Drivers. Driver name and phone are customer-visible when assigned; deactivate drivers to stop new assignments. Open an order by clicking its number, then use Delivery management to assign a driver and enter courier, tracking number, estimated date and a public customer note. Save delivery details updates metadata only: it never marks the order delivered or changes inventory. Completed orders are read-only. The customer sees these fields in that individual order's shipment panel; the note is red. Estimated dates may change and are not live courier tracking. Unassigned/blank values are omitted. Live online payments remain Coming soon per the owner's instruction.

Apply supabase/migrations/202611020001_delivery_management.sql for a new deployment. It was applied to the connected project during this change. Driver registry is admin-only; customers can read only their own order snapshot.

## Gifts and publicly available discount codes
Marketing > Gifts > Add record: enter translated title and description (including conditions and how customers receive the gift), optional photograph, start/end dates, and enable Active when ready. These are gift announcements; they do not automatically add inventory to an order or process a claim.
Marketing > Discount codes: enable Show in customer Gifts & Offers to list a code. Existing codes remain unlisted by default. Only active campaigns within their availability dates appear. Coupons still use the existing checkout validation, subtotal minimum and discount calculation. Disabled or expired codes stop appearing automatically. Customers open the gift icon beside the notification bell, read the details and copy a code for checkout.

## Discount redemption limits
Marketing > Discount codes now shows redemptions, distinct customers and remaining uses. Edit a code to enable One use per customer and optionally set Maximum total redemptions. Blank means unlimited total uses; zero is invalid. New codes default to one use per customer; existing codes keep their previous unrestricted behavior until you choose limits.
Usage is counted only when an order is committed. Checkout review does not reserve a use, and idempotent retries do not add another use. Cancelled, returned and refunded orders retain their redemption record. Existing order history is included for codes that still exist. A code with recorded uses cannot be renamed/deleted; disable it and create a new code instead. Reaching the cap hides the code from public offers; signed-in customers also stop seeing codes they have already used when once-per-customer is enabled.

## Delete coupons and banners
In Marketing > Discount codes or Banners, click Delete beside a campaign and confirm. It is disabled and moved to Deleted records, disappearing from customer banners/offers and new checkout attempts. Order receipts and coupon usage history are kept. Select Deleted records to Restore it. Restored campaigns remain inactive; edit and enable Active when ready. Stored campaign images remain available for restoration. Used coupon codes cannot be reused as fresh campaigns; restoring preserves their usage counts.
