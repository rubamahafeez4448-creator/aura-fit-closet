-- Run this once in the Supabase SQL Editor as a project administrator.
-- It confirms existing email-password accounts only.
--
-- New accounts remain governed by:
-- Authentication > Providers > Email > Confirm email
-- That setting must be disabled for sign-up without verification.

update auth.users
set
  email_confirmed_at = coalesce(email_confirmed_at, now()),
  confirmed_at = coalesce(confirmed_at, now()),
  updated_at = now()
where email_confirmed_at is null;
