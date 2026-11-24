# Grid test products

Run `supabase/add-grid-test-products.sql` in the Supabase project SQL Editor, then refresh the customer app. It inserts three explicitly labeled fictional test listings: headphones (39,000 IQD), sneakers (45,000 IQD), and backpack (29,000 IQD), with 12 sample units each. Existing products and inventory are not overwritten. These are testing values, not real commercial offers.

To hide these listings later while preserving any test order history, run `supabase/hide-grid-test-products.sql`.

Reference stock photographs (not actual inventory):
- Sound On / Pexels: https://www.pexels.com/photo/white-headset-on-white-background-3394648/
- Sneep Crew / Pexels: https://www.pexels.com/photo/close-up-shot-of-white-sneakers-9400701/
- Erik Mclean / Pexels: https://www.pexels.com/photo/close-up-of-a-backpack-16359294/

The SQL was validated in the local test database, including reruns and hiding. It has not been executed on the hosted project. Product detail styling uses a white square photo area on phones, tighter spacing and a clearer price hierarchy. Flutter analysis and all 49 widget tests pass; all 19 database tests pass.
