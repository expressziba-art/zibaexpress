# Buyer authentication setup
The buyer app uses the existing Supabase Auth project; seller and admin login screens are unchanged.

## Google
Enable Google under Supabase Authentication > Providers using a Google OAuth web client. Set its authorized redirect URI to https://jtazrroeztbjuximnjaw.supabase.co/auth/v1/callback. Keep the Google client secret only in Supabase.
In Supabase Authentication > URL Configuration, allow com.zibaexpress.buyer://auth/ and the exact web origins/paths used for development and production (for example http://127.0.0.1:3007/). Android and iOS URL handlers are included. This uses browser OAuth, not a native Google account picker.

## Phone
Enable Phone and configure an SMS provider. Delivery may incur provider fees. The app normalizes Iraqi local numbers to +964 and accepts international + numbers. OTP verification, resend cooldown and provider errors are implemented; a resend cooldown is UX only, Supabase rate limits remain authoritative.

## Email/recovery
Configure production SMTP and redirect URLs. Registration sends full_name metadata and requires password confirmation. Recovery uses a passwordRecovery auth event and /recover-password screen. Test a recovery link from a cold launch and existing session before release.

## Required end-to-end verification
Google consent/return on Android and web; phone delivery, invalid/expired OTP and resend; email confirmation, password recovery; small screens and Arabic/Kurdish RTL. Do not treat compilation as provider verification.
