# ZibaExpress Sellers

A separate Flutter app for Android and web. Sellers sign in or create an account, then submit a store application. Administrators review it under Sellers in ZibaExpress Studio.

Apply the shared Supabase migration 202611030005_seller_registration.sql before submitting applications. Use the same Supabase URL and publishable key as the buyer app.

From this directory, run on a connected Android phone:

    flutter run --dart-define-from-file=../mobile/config/supabase.local.json

To run from VS Code, open this `seller` directory, select the connected Android phone
in the device picker, then choose **ZibaExpress Sellers (Connected Phone)** in Run and Debug
and press **F5**. The project includes the Flutter SDK location and Supabase launch arguments.

The Android application ID is com.zibaexpress.zibaexpress_sellers. Web sessions use a seller-specific storage key.
