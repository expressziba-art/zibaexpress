# Seller background removal — implementation and verification

## Architecture
- `lib/background_removal_service.dart`: shared platform gating, native readiness check, timeouts, PNG validation. No server calls.
- `lib/product_photo_studio.dart`: processes only the selected layer's original bytes. A failure leaves all layers and editing controls intact. Existing transforms, transparency and undo are preserved.
- Android `MainActivity.kt`: existing Google ML Kit Subject Segmentation 16.0.0-beta1 foreground bitmap path retained. Added Android version/model readiness checks with ModuleInstall; absent models trigger a download and a retry message.
- iOS `Runner/AppDelegate.swift`: native Vision VNGenerateForegroundInstanceMaskRequest (iOS 17+), all foreground instances, uncropped RGBA PNG, EXIF normalization and a 1600px processing bound. Work runs off the main thread. Older systems and simulators get a recoverable unsupported message.
- Added the previously absent iOS runner, camera/gallery acquisition and permission descriptions. Android photo acquisition is unchanged.

## native_cutout evaluation (2026-11-24)
Considered 0.4.0. Its source listing describes the same Vision/ML Kit engines, Flutter and plugin_platform_interface dependencies, iOS 17 runtime and real-device requirement. License page contains MIT, although package metadata labels it unknown. Changelog has releases 0.1–0.4 including model lifecycle and compatibility improvements; this does not establish long-term maintenance guarantees. Its file-path API and additional Android engine duplicate our working byte-based channel. Not adopted; no package code copied.
Sources:
- https://pub.dev/packages/native_cutout
- https://pub.dev/packages/native_cutout/license
- https://pub.dev/packages/native_cutout/changelog
- https://developer.apple.com/documentation/vision/vngenerateforegroundinstancemaskrequest
- https://developers.google.com/ml-kit/vision/subject-segmentation/android

## Verification limits
Windows cannot compile or execute Apple's Vision framework. iOS native compilation and real-device quality are NOT verified. An Android Samsung SM A376B was connected when the real-image probe was launched, but the session ended and the device disconnected before results could be retrieved. Do not treat that probe as a passing test.
Four sample images (clothing, shoes, laptop, headphones with narrow edges) and the probe remain under workspace `work/cutout_samples.json` and `work/native_cutout_probe.dart`; these are not shipped in the app. Visual quality remains unverified for these categories.

## Next device checks
On Android reconnect, reinstall the NORMAL APK or run the normal seller launch configuration: the test probe may be installed. Re-run the native probe separately and check that each PNG contains both foreground and transparent pixels; inspect difficult edges against white and dark backgrounds. Test first-use download, offline cached model, cancellation/retry, and each selected layer independently.
On a Mac with Xcode supporting iOS 17 APIs, run flutter pub get, configure signing for the seller iOS bundle, build/run on a real iPhone. The new iOS runner still needs the normal signing setup; seller push remains Android-only. Test the same four categories, low-contrast fabric, shoelaces, cables, EXIF-rotated images, and gallery/camera permission denial. Confirm masks preserve subjects and uncropped composition placement. Test iOS 15/16 unsupported handling without losing edits.

Automated checks: seller analysis passed with no issues; all 11 service/editor/picker tests passed. Service tests mock native responses and do not verify Vision or ML Kit segmentation quality.

## Android device follow-up — 2026-11-24
Actual native processing completed on Samsung SM A376B over ADB, using the shared service and existing ML Kit engine. All four PNGs decoded successfully and contained visible foreground plus transparent background:

| Sample | Size | Transparent pixels | Opaque pixels |
|---|---|---:|---:|
| Shoes | 1000×667 | 499094 | 167906 |
| Clothing (worn shirt) | 1000×1000 | 384512 | 615488 |
| Laptop | 1000×667 | 539555 | 127445 |
| Headphones | 1000×671 | 574261 | 96739 |

Visually inspected the four exported PNGs. Product silhouettes retained; headphone inner opening removed. Worn clothing retains the wearer, not just the garment. These outputs had binary alpha (no intermediate-alpha pixels), so fine translucent/fuzzy edges are not demonstrated. This confirms the sampled categories, not universal segmentation quality or first-use/offline model behavior. Output files: workspace work/cutout-{shoes,clothing,laptop,headphones}.png. iOS remains uncompiled/untested on this Windows host.
