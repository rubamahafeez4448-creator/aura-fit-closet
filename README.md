# Aura Fit Closet

## Supabase accounts and local data

Sign-up and login use Supabase Authentication. The project's base URL and
public publishable key are configured as app defaults. Override them at
build/run time when using a different Supabase project; never use the
`service_role` key in the app:

In VS Code, choose **Aura Fit Closet (Supabase)** from Run and Debug. It prompts
for the project base URL and publishable key each launch and passes them as
Dart defines; do not enter a secret/service-role key.

```powershell
flutter run -d chrome `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLIC_KEY
```

Use the project URL shown in Supabase's API settings (the base URL only); do
not append `/auth/v1`, `/rest/v1`, or use the Dashboard URL. A 404 during
sign-up or login usually means this URL does not point to the project's Auth
API. The app uses Supabase Auth's SDK methods (`signUp` and
`signInWithPassword`), which call the correct Auth endpoints automatically.

In the Supabase SQL Editor, run [`supabase/schema.sql`](supabase/schema.sql).
It creates the `profiles`, `user_preferences`, and `login_history` tables,
enables user-scoped Row Level Security, and creates a profile automatically
when Supabase Authentication creates an account. Profiles use the Supabase Auth
user UUID as `user_id`.

For development/testing without verification emails, disable **Confirm email**
for the Email provider in **Supabase Dashboard > Authentication > Providers**.
The app requires a session from sign-up; if Supabase returns no session, sign-up
shows an actionable error instead of reporting success while leaving the user
signed out. The setting in [`supabase/config.toml`](supabase/config.toml) also
disables email confirmations when using the local Supabase CLI; it does not
change the setting on a hosted project.

To confirm accounts that were created while hosted email confirmation was
enabled, run [`supabase/confirm_existing_users.sql`](supabase/confirm_existing_users.sql)
once in the Supabase SQL Editor as a project administrator. Confirm email must
also be disabled in the hosted Dashboard for future accounts to sign in
without a verification step.

SQLite remains the device-local store for wardrobe items, favorites, outfits,
and wear history. Each row is scoped to the Supabase user UUID, and existing
local data remains on the device. When a Supabase account matches an older
local account by email, that local data is moved to the Supabase UUID. No
password is stored in the profile table; Supabase Authentication handles
passwords. The app does not silently create local-only accounts when Supabase
is unconfigured.

Current weather is fetched live from Open-Meteo using either the city saved in
the profile or, after the user opts in and grants permission, the device's
current coordinates. Location coordinates are sent to Open-Meteo for weather;
the app does not save the coordinates. Weather suggestions and Mix & Match use
only the user's own wardrobe. Mark clothing as worn to maintain wear history
and surface older, rarely worn pieces.

Passwords must meet Supabase's configured minimum length (6 characters by
default). Names accept letters and spaces only. Change Password in Profile asks
for the current password and verifies it before updating.
