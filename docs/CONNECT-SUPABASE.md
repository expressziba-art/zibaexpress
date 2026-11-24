# Connect the customer app

The app is prepared locally; a hosted Supabase project has not yet been connected or tested.

1. Sign in at https://supabase.com/dashboard under your own account. Create the ZibaExpress project. Choose the organization/plan and region appropriate to your business. Keep the database password private. Do not send it in chat or put it in app code.
2. Once the database is ready, open the project's SQL Editor. For a **new, empty project only**, paste and run the complete contents of `supabase/bootstrap.sql`. It applies the all migrations in one transaction. It does not drop existing tables, but it must not be rerun against an already initialized project. For an existing initialized project, apply only pending migrations instead.
3. If this is a development project, optionally run `supabase/seed.sql` to load clearly fictional products and example delivery areas. Otherwise add your actual catalog and delivery zones through trusted database operations. Never treat the example fees as approved business pricing.
4. Open the project's **Connect** panel and copy its **Project URL** and **publishable key**. The legacy **anon** key is also supported. Do not use `sb_secret_…`, a service-role key, an access token or a database password in the customer app.
5. Copy `mobile/config/supabase.example.json` to `mobile/config/supabase.local.json` and replace the two example values. This local file is ignored by Git and excluded from the source ZIP.
6. In Auth URL configuration, use `http://localhost:3004` for the connected web app's local Site URL and allowed redirect, and add `http://127.0.0.1:3004` if you use that address. Keep email confirmation enabled; production email delivery/SMTP and mobile deep links need separate verification.
7. In VS Code open the `mobile` folder, select **ZibaExpress Connected Customer (Chrome)** and press F5. It uses `lib/main.dart` on port 3004. The existing demo launchers still use `lib/demo.dart` and remain separate.
8. Optional read-only checks: from the repository root run `python scripts/check_supabase.py`. This checks Auth, public catalog access and the catalog RPC without signing in or writing data. It never prints the key.

## Live customer verification

- Register a customer and complete email confirmation, then sign in.
- Edit a profile name/phone and preferences. Reload and verify they remain saved.
- Create two addresses, change the default, edit one and delete the default. Verify exactly one remaining address becomes default.
- Sign in as a second customer and confirm the first customer's profile, addresses and orders are inaccessible.
- Verify cart and favorites from a second browser session.
- Confirm real order history is empty for a new customer; sample orders must appear only in demo mode.

Profile email is read-only in the connected profile editor; changing an authentication email requires its own verified flow. Notification preferences are saved, but no push or marketing delivery worker has been configured. Saved addresses can be selected at checkout, with the default preselected. Server quote/review and guarded confirmation are implemented; apply the checkout-review migration to enable them on an existing project. Hosted end-to-end verification remains pending. Do not start accepting commercial orders until live checkout, recovery, inventory contention and operational delivery testing are complete.

Official reference: https://supabase.com/docs/guides/getting-started/quickstarts/flutter
