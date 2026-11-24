# Customer advertisement carousel

The customer home screen reads up to five active, currently scheduled rows from `banners`, newest start date first. Slides rotate every six seconds, support swiping and manual navigation, and include a pause control. Reduced-motion preferences disable automatic rotation. Banner height is 164px on phones and 200px on wider screens.

The admin Marketing banner studio provides translated titles, subtitles, badges and button labels (en, ar, ckb), six gradient styles, image uploads, split or full-background layouts, cover/contain fitting and horizontal/vertical focal positioning. Live phone and wide previews show the result while editing. Starter designs, scheduling and draft/published controls support preparing campaigns before release. Destinations include the catalog, a category, and Gifts & offers. Apply `202611030002_banner_studio.sql` before using these settings. The customer app reads updated banners when reopened/refreshed.

A branded fallback appears when no advertisements are scheduled. Multiple slides and their controls appear once at least two active banners exist. No sample promotions were added to the hosted database.
