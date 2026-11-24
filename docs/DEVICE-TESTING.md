# Customer device verification

Automated checks cover 320px, 390px and desktop layouts in English, Arabic and Sorani; the inbox also runs at 320px with text scaling 1.3. A delayed catalog stays in its placeholder state for ten simulated seconds, then displays a connection error and recovers after a manual retry. System Back is tested from Account, Updates, Product and Checkout with a home route underneath.

These widget tests do not establish real-phone network, OS notification delivery or native Android predictive-back behaviour. ADB inspection from the agent environment failed with `Cannot mkdir \.android: Permission denied`; no physical-device pass is claimed. Firebase packages downloaded, but Flutter pub reported Windows plugin symlinks need Developer Mode. Web analysis/tests/build run successfully independently of that native setup.

On the Samsung, after a full restart/rebuild:
- Browse all categories, including long Arabic and Sorani labels, at normal and enlarged text sizes.
- Turn Wi-Fi/mobile data off, open uncached products/orders/updates, confirm a helpful retry screen, restore connectivity, retry.
- With an order quote open, disconnect before confirmation; confirm no duplicate order on retry.
- Navigate Home → Product → Cart → Checkout → Account and test toolbar and Android Back. Test Account opened via Orders after checkout.
- Switch accounts and verify no other customer's inbox, orders or addresses appear.
- Once Firebase and server deployment are configured, lock the phone and change a test order status. Check background delivery, tap navigation, opt-out and logout.

Do not mark real orders delivered solely for testing. Use only explicitly identified test orders.

## Verification — 1 November 2026

Reran the focused RTL, localization, Account/Updates/Product/Checkout Back navigation, slow/offline catalog recovery and compact inbox suite: all 13 tests passed. The delay and network failure are simulated. Physical Android control remains unavailable from this agent: ADB still fails with Cannot mkdir '\.android': Permission denied, including with a workspace ANDROID_USER_HOME override.

The user separately confirmed on the physical phone that a background order notification arrived and tapping it opened the updates inbox. Hosted opt-out verification showed order_updates=false, zero device registrations and no new notification when test order ZE-16 moved to preparing. Native layout, real connectivity loss and Android Back still require physical-phone verification.

