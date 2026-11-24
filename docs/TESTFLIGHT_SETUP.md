# Private iPhone testing — setup status

Updated 2026-11-24.

## Connected

- Private GitHub repository: https://github.com/expressziba-art/zibaexpress
- Both apps are in this repository: buyer `mobile/`, seller `seller/`, shared code `packages/`.
- Codemagic is connected and has detected the root `codemagic.yaml`.
- Separate manual workflows: `buyer-testflight` and `seller-testflight`.
- Public App Store submission is disabled. Export is restricted to internal TestFlight testing.
- Build numbers use the latest TestFlight build plus one, with the CI build number as a floor. Run builds for each app serially.

## Blocking prerequisites

The owner confirmed they have not enrolled in the Apple Developer Program. No signing credentials, signed IPA, or TestFlight upload has been created.

1. Enroll through https://developer.apple.com/programs/enroll/ and wait for membership activation. Enrollment and payment must be completed by the owner.
2. In Apple Developer, register explicit identifiers and enable Push Notifications:
   - Buyer: `com.zibaexpress.zibaexpress`
   - Seller: `com.zibaexpress.zibaexpressSellers`
3. In App Store Connect, create separate app records using those identifiers. Record each numeric Apple app ID. Create an internal tester group named `ZibaExpress Internal` for each app. Internal testers must be eligible App Store Connect users.
4. Create an App Store Connect API key with the permissions required for signing and TestFlight. In Codemagic Settings → Integrations → Developer Portal, configure the integration named **ZibaExpress Apple** using its Issuer ID, Key ID and private `.p8` file. Never commit that file or paste it into chat.
5. In Codemagic Code signing identities, generate/import an Apple Distribution certificate and App Store provisioning profile for each bundle identifier, using the Apple integration. Enable push in both profiles.
6. Register both iOS apps in the existing Firebase project, download their respective `GoogleService-Info.plist` files and configure an Apple APNs key in Firebase Cloud Messaging. The Android JSON files cannot replace these iOS files.

## Codemagic environment groups

Create the following groups in the application's Environment variables settings. Mark configuration values secure; never use a Supabase service-role key in either app.

`ziba-common-ios`:
- `SUPABASE_URL`: existing HTTPS project URL
- `SUPABASE_PUBLISHABLE_KEY`: existing public client key
- `USES_NON_EXEMPT_ENCRYPTION`: `true` or `false` after reviewing Apple's export-compliance questions; not guessed by the build

`ziba-buyer-ios` and `ziba-seller-ios`, separately:
- `GOOGLE_SERVICE_INFO_PLIST_BASE64`: base64 of the corresponding iOS Firebase plist
- `APP_STORE_APPLE_ID`: numeric ID of the corresponding App Store Connect record

Then select the corresponding workflow in Codemagic and start a manual build. The workflow runs analysis and tests before generating a signed IPA and submitting to the internal group. Do not enable public App Store submission.

## Local changes and audit

- iOS deployment target: 15.0 for both applications; native seller background removal requires a real device on iOS 17+.
- Both runners include camera, photo library and microphone descriptions; remote notification background mode and production APNs entitlements are configured.
- Buyer retains background fetch for Firebase phone authentication. Existing auth callback schemes remain; CI adds Firebase callback schemes from the iOS plist.
- Firebase initialization and token registration now support iOS without using Android Firebase options. Registration waits for an APNs token.
- The existing Android implementation is preserved.
- Native plugins examined: Firebase core/auth/messaging, image picker, record, audioplayers, app links, shared preferences, path provider, URL launcher. Their declared iOS minimums fit iOS 15. Native dependency resolution still needs a Mac build.
- Seller rotation, zoom and image composition remain Flutter operations. Existing iOS Vision foreground-mask code returns transparent PNGs; it has not been verified on an iPhone.
- Seller iOS printing, financial-statement saving and barcode-scanning parity remain outstanding. Native gallery video handling currently accepts MP4; iPhone MOV support requires additional work/testing.
- Git excludes local configuration, Firebase files, signing keys/certificates, private server credentials and build artifacts. The tracked-file scan only flagged a deliberate fake secret in a validation test.

## Verification and limitations

- Buyer and seller static analysis: passed.
- Seller test suite from the preparation pass: 36 passed.
- Buyer full suite: 114 passed, 6 failed. Five failures are in `account_test.dart` (tests target the removed profile/address chip layout); one is in `loading_recovery_test.dart`. These must be repaired and rerun before a successful CI release. Tests have not been disabled.
- No macOS/Xcode compilation, provisioning validation, signed IPA installation or real iPhone test has been performed.
- On iPhone, verify camera/gallery permission denial and recovery, all photo layers and difficult cutout edges, audio recording/playback, keyboard and safe areas, email/Google/Apple/phone authentication and callbacks, password reset, foreground/background/terminated push and notification navigation.
- Apple sign-in uses the existing Supabase OAuth flow; its Apple provider credentials and redirect settings must also be configured. Firebase phone authentication must be tested with APNs and reCAPTCHA fallback.

References: https://docs.codemagic.io/yaml-quick-start/building-a-flutter-app/ , https://docs.codemagic.io/yaml-publishing/app-store-connect/ , https://firebase.google.com/docs/auth/ios/phone-auth
