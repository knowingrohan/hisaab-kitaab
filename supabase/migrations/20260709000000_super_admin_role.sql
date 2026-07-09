-- Super-admin (developer) role: reuses co_owners for owner-equivalent CRUD access
-- (is_owner() already matches co_owners by email, so no RLS policy changes are needed
-- here — every existing "_owner_all" policy already covers this tier).
--
-- This migration only adds a way to distinguish "developer" co-owners from ordinary
-- business co-owners, so get_my_role() and the web admin panel can tell them apart
-- for UI purposes (e.g. showing a super-admin-only /admin view).

ALTER TABLE public.co_owners
  ADD COLUMN IF NOT EXISTS is_developer boolean NOT NULL DEFAULT false;

-- Returns true if the current user is a co-owner flagged as a developer/super-admin.
CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.co_owners
    WHERE email = (SELECT email FROM auth.users WHERE id = auth.uid())
      AND is_developer = true
  )
$$;

-- get_my_role() now distinguishes 'super_admin' from 'owner'. Super-admins still pass
-- is_owner() (co_owners match), so they retain full CRUD via existing RLS policies —
-- this only changes what the app is told the role is called.
CREATE OR REPLACE FUNCTION public.get_my_role()
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
VOLATILE
SET search_path = public
AS $$
DECLARE
  v_email text;
BEGIN
  SELECT email INTO v_email FROM auth.users WHERE id = auth.uid();

  -- Super-admin check (developer-flagged co-owner) — checked before owner so the
  -- web panel can show the cross-vendor /admin view instead of the plain owner view.
  IF public.is_super_admin() THEN RETURN 'super_admin'; END IF;

  -- Owner check (primary owner_uid or ordinary co-owner)
  IF public.is_owner() THEN RETURN 'owner'; END IF;

  -- Staff check (by user_id after first sign-in, or by email before)
  IF public.is_active_staff() THEN RETURN 'staff'; END IF;
  IF EXISTS (SELECT 1 FROM public.staff WHERE email = v_email AND is_active = true) THEN
    UPDATE public.staff SET user_id = auth.uid() WHERE email = v_email AND is_active = true;
    RETURN 'staff';
  END IF;

  -- Customer check (by user_id or email)
  IF public.my_customer_id() IS NOT NULL THEN RETURN 'customer'; END IF;
  IF EXISTS (SELECT 1 FROM public.customers WHERE email = v_email AND is_active = true) THEN
    UPDATE public.customers SET user_id = auth.uid() WHERE email = v_email AND is_active = true;
    RETURN 'customer';
  END IF;

  RETURN 'unknown';
END;
$$;

-- Seed: developer/super-admin account
INSERT INTO public.co_owners (email, is_developer)
VALUES ('rohanm789@gmail.com', true)
ON CONFLICT (email) DO UPDATE SET is_developer = true;
