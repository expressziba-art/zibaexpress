# Free physical iPhone testing from Windows

## Workflows and artifacts

| Workflow | Display name | Download |
|---|---|---|
| `ios-buyer-unsigned` | ZibaExpress Buyer – Free iPhone Testing | `ZibaExpress-Buyer-unsigned.ipa` |
| `ios-seller-unsigned` | ZibaExpress Seller – Free iPhone Testing | `ZibaExpress-Seller-unsigned.ipa` |

Both use Mac mini M2, a 45-minute timeout, manual triggers, release mode, Runner scheme, and physical-device ARM64 builds. No flavors are defined. Minimum iOS is 15; seller background removal needs iOS 17+. Existing TestFlight workflows are preserved unchanged. Nothing is sent to Apple or TestFlight by these new workflows.

## Start a build

1. Open Codemagic → Applications → zibaexpress → Start new build.
2. Choose `main`, then the Buyer or Seller **Free iPhone Testing** workflow. Do not select a TestFlight workflow.
3. Check Billing first: free personal-account minutes apply to M2 machines. Do not enable a subscription. Run one workflow at a time and check the allowance before another build.
4. Wait for build and IPA validation to succeed. Open the completed build's Artifacts and download its named IPA. Download `unsigned-build.log` if a build fails.

The application's `ziba-free-ios` environment group supplies `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`. Only a public client key is allowed. Apple credentials are never needed. Firebase is optional: to enable it, add a separate per-app group to the corresponding workflow containing `GOOGLE_SERVICE_INFO_PLIST_BASE64` for that exact iOS bundle. Never use one plist for both apps or an Android google-services.json file.

## Windows and iPhone installation

1. Download the Windows version from https://sideloadly.io/ only. Install the Apple drivers/dependencies linked by the current Sideloadly installer; if it requests desktop iTunes or iCloud, use its official Apple download links. Follow its current instructions about Microsoft Store versions rather than mixing driver packages.
2. Connect the iPhone with a data-capable USB cable. Unlock it, select **Trust This Computer**, and enter the device passcode on the phone. Confirm Sideloadly detects it.
3. Open Sideloadly and select the device. Drag the Buyer IPA into its IPA area. Select Apple ID sideload mode and enter your free Apple account yourself. Complete two-factor prompts yourself; do not share passwords or codes in chat.
4. Leave bundle identifiers unchanged if Apple accepts them. If Sideloadly must change an identifier for free provisioning, use a stable distinct identifier for each app and read the authentication limitations below. Do not change the production project IDs.
5. Start signing/installing. Sideloadly supplies the free-account development signature; the Codemagic artifact itself is intentionally unsigned and cannot be installed directly.
6. If requested, enable **Settings → Privacy & Security → Developer Mode** on iPhone, restart, and confirm. The option may appear only after attempting a development installation.
7. If iOS asks to trust the developer, use **Settings → General → VPN & Device Management**, select the developer account and Trust. Keep the phone online for verification.
8. Repeat with the Seller IPA. Free provisioning has device/App ID/installed-app limits, so other sideloaded apps may consume your allowance.
9. Free development signing normally expires after seven days. Re-sign/reinstall the same IPA with the same Apple account and bundle identifier before expiry, or use Sideloadly's refresh feature. A new Codemagic build is not needed just to renew signing. Avoid uninstalling if you want to preserve local data.

## Isolation and limitations

- Production identifiers remain `com.zibaexpress.zibaexpress` and `com.zibaexpress.zibaexpressSellers`.
- Only the disposable CI checkout removes the APNs entitlement, background modes, and signing settings. `IOS_FREE_DEVICE_TESTING` disables push initialization on iOS only. Android and normal iOS builds retain their behavior.
- No App Groups, iCloud, Associated Domains, explicit Keychain groups, native Apple sign-in entitlements or extensions were found in the runners. The packager rejects application extensions/provisioning profiles. Sideloadly supplies normal signing entitlements.
- Push notifications and background notification delivery are unavailable in free-account builds. In-app data refresh and notifications fetched from Supabase are separate features.
- With no matching iOS Firebase plist, Firebase phone authentication is unavailable and reports an error instead of attempting invalid initialization. Use an existing email account. The app's verified-phone checkout requirement is not bypassed.
- With a real matching plist, Firebase initialization remains available. Phone auth may require reCAPTCHA because APNs is unavailable; this must be tested. No app-verification bypass is enabled.
- Google and Apple sign-in use existing Supabase browser OAuth. Provider configuration and callback URLs must be correct; Apple sign-in may still need paid developer/service configuration. Neither is claimed verified here.
- If Sideloadly changes a bundle identifier, Firebase's registered iOS app and API-key restrictions may no longer match. Register a corresponding Firebase test iOS app and rebuild with its configuration/consistent test identifier before relying on native auth. Custom callback schemes must also match Supabase redirects. Signing-team changes may invalidate saved Keychain sessions, requiring sign-in again.
- Camera/gallery, product editor, browsing, cart, orders and dashboard are retained, but real iPhone validation is still required. No new GPS feature is added: the existing apps do not include a location plugin or iOS location usage description.
- Native seller cutouts require iOS 17+ on a physical device; older devices keep editing without cutout support. Seller iOS printing, statement saving, barcode scanning and MOV video support have existing limitations.
- Backend calls use the live configured project. Orders/messages submitted during testing are real unless you explicitly use test data/accounts.

## Validation

CI packages the real `build/ios/iphoneos/Runner.app` under `Payload/Runner.app` using `ditto` and ZIP symlink preservation. It checks bundle ID, device platform, executable permissions and ARM64 architecture before packaging, then validates the resulting ZIP, Info.plist, Mach-O header and Flutter framework presence. An app directory is never simply renamed to IPA.

Windows can validate scripts/YAML and Dart checks, but cannot perform Xcode compilation or prove iPhone installation. Existing buyer test-suite failures recorded in `TESTFLIGHT_SETUP.md` remain; unsigned exploratory workflows run analysis, not the full release test gate. Production TestFlight workflows keep their test gate.

## Troubleshooting

- Missing configuration: check `ziba-free-ios`; never substitute a server key.
- Build failure: inspect the first Xcode/Flutter error in the build log, not only the final exit code.
- Signing/App ID limit: inspect Sideloadly's specific provisioning error; wait for free-account limits to reset or remove an unneeded sideloaded app. Do not buy services automatically.
- Expired/untrusted app: renew signing, enable Developer Mode and trust the profile as directed by iOS.
- OAuth returns to the wrong app: verify the callback scheme/allowlist and avoid testing competing apps with identical schemes simultaneously.
- iOS Firebase failure: verify the actual signed bundle ID and matching iOS Firebase app; do not use Android credentials.

References: [Codemagic Flutter](https://docs.codemagic.io/yaml-quick-start/building-a-flutter-app/), [Codemagic free allowance](https://docs.codemagic.io/billing/pricing/), [Sideloadly](https://sideloadly.io/), [Apple membership](https://developer.apple.com/support/compare-memberships/).
