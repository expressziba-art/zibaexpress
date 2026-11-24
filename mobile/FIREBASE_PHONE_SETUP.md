# Firebase buyer phone verification — setup and handoff

Implemented: My profile and checkout request and confirm codes with Firebase Auth. The verify-firebase-phone Edge Function validates Google's signature, project, expiry, recent phone sign-in and international number before confirming that number on the currently signed-in Supabase user. Existing buyer IDs and orders stay unchanged. No secret is added to the app.

## Remaining deployment steps
1. Firebase project zibaexpress > Authentication > Sign-in method > Phone: enable it. For free development testing, configure fictional number +12025550123 and code 123456. No real SMS is sent to this configured test number. Real SMS requires billing and allowed destination regions.
2. Android: register the running build's SHA-1 and SHA-256 fingerprints for com.zibaexpress.zibaexpress. Keep its existing Firebase public configuration. Rebuild the installed app because firebase_auth is a new native dependency.
3. Web: register a Firebase Web app and add its public appId as FIREBASE_WEB_APP_ID in mobile/config/supabase.local.json. The existing FIREBASE_APP_ID is Android-only. Authorize the actual testing domain in Firebase Auth. Rebuild web after adding this setting. iOS needs its own Firebase app setup before testing there.
4. Deploy from outputs/zibaexpress using an authenticated Supabase CLI:
   supabase functions deploy verify-firebase-phone --project-ref jtazrroeztbjuximnjaw
   Keep gateway JWT verification enabled. This function also checks the Supabase session itself. It uses the platform's server-only service-role environment variable, never a client key.
5. Apply supabase/migrations/202611120001_buyer_verified_phone.sql if not already applied to enforce phone verification when orders are inserted. This migration has not been confirmed deployed.

## Test sequence
Use a disposable email buyer account. My profile > enter +12025550123 > Save > Send code > 123456 > Verify. Confirm the profile saves, the verified badge survives sign-out/sign-in, and checkout opens. Wrong codes must fail. Cancel must not save an unverified number. Try a number already belonging to another account; linking must fail. Do not apply a shared test number to a real seller/admin account. Remove configured test credentials before launch.

## Scope and current limitations
This change replaces SMS delivery for verification of an existing buyer account. The phone-only sign-in mode in buyer_auth.dart still uses Supabase OTP; do not claim that route has migrated to Firebase. Email/Google Supabase authentication is unchanged. A separate secure session exchange is required for Firebase phone-only sign-in.

Verification performed: Flutter web release build succeeded; new Dart service analyzed without errors; 8 token-claim validation tests passed. No end-to-end SMS or Firebase console setup verified. No Edge Function deployment verified. Browser access was unavailable while completing this work.
