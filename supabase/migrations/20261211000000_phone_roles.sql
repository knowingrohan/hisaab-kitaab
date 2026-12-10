-- Phone-based roles: admins table, normalised staff phones, no first-owner rule.

CREATE OR REPLACE FUNCTION public.normalize_phone(p text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN d ~ '^[6-9][0-9]{9}$'      THEN '91' || d
    WHEN d ~ '^0[6-9][0-9]{9}$'     THEN '91' || substr(d, 2)
    WHEN d ~ '^91[6-9][0-9]{9}$'    THEN d
    ELSE NULL
  END
  FROM (SELECT regexp_replace(coalesce(p, ''), '\D', '', 'g') AS d) s
$$;

-- Phone of the signed-in user, as auth stores it (12 digits, no '+').
CREATE OR REPLACE FUNCTION public.my_phone()
RETURNS text
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT public.normalize_phone(phone) FROM auth.users WHERE id = auth.uid()
$$;

CREATE TABLE public.admins (
  id           uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  phone        text        NOT NULL UNIQUE,
  name         text        NOT NULL,
  is_developer boolean     NOT NULL DEFAULT false,
  user_id      uuid        REFERENCES auth.users,
  created_at   timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.admins ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.is_developer()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.admins
    WHERE phone = public.my_phone() AND is_developer
  )
$$;

-- Admin (by phone), primary owner (owner_uid) or legacy co-owner (email).
CREATE OR REPLACE FUNCTION public.is_owner()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT
    EXISTS (SELECT 1 FROM public.app_config WHERE owner_uid = auth.uid())
    OR EXISTS (
      SELECT 1 FROM public.co_owners
      WHERE email = (SELECT email FROM auth.users WHERE id = auth.uid())
    )
    OR EXISTS (SELECT 1 FROM public.admins WHERE phone = public.my_phone())
$$;

CREATE POLICY "admins_owner_read" ON public.admins
  FOR SELECT TO authenticated
  USING (public.is_owner());

CREATE POLICY "admins_owner_insert" ON public.admins
  FOR INSERT TO authenticated
  WITH CHECK (public.is_owner() AND (NOT is_developer OR public.is_developer()));

CREATE POLICY "admins_owner_delete" ON public.admins
  FOR DELETE TO authenticated
  USING (public.is_owner() AND (NOT is_developer OR public.is_developer()));

-- Admin phones are stored normalised too.
CREATE OR REPLACE FUNCTION public.normalize_phone_trigger()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.phone := public.normalize_phone(NEW.phone);
  IF NEW.phone IS NULL THEN
    RAISE EXCEPTION 'invalid Indian mobile number';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER admins_normalize_phone
  BEFORE INSERT OR UPDATE ON public.admins
  FOR EACH ROW EXECUTE FUNCTION public.normalize_phone_trigger();

-- Staff: normalised unique phone, email optional.
UPDATE public.staff SET phone = coalesce(public.normalize_phone(phone), phone);
ALTER TABLE public.staff ALTER COLUMN email DROP NOT NULL;
ALTER TABLE public.staff DROP CONSTRAINT IF EXISTS staff_email_key;
CREATE UNIQUE INDEX staff_phone_key ON public.staff (phone);

CREATE TRIGGER staff_normalize_phone
  BEFORE INSERT OR UPDATE ON public.staff
  FOR EACH ROW EXECUTE FUNCTION public.normalize_phone_trigger();

CREATE OR REPLACE FUNCTION public.get_my_role()
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
VOLATILE
SET search_path = public
AS $$
DECLARE
  v_phone text := public.my_phone();
BEGIN
  IF v_phone IS NULL THEN RETURN 'unknown'; END IF;

  IF public.is_developer() THEN RETURN 'developer'; END IF;
  IF EXISTS (SELECT 1 FROM public.admins WHERE phone = v_phone) THEN
    UPDATE public.admins SET user_id = auth.uid() WHERE phone = v_phone AND user_id IS NULL;
    RETURN 'admin';
  END IF;

  IF EXISTS (SELECT 1 FROM public.staff WHERE phone = v_phone AND is_active) THEN
    UPDATE public.staff SET user_id = auth.uid() WHERE phone = v_phone AND is_active;
    RETURN 'staff';
  END IF;

  RETURN 'unknown';
END;
$$;

-- No first-run owner claim any more: admins come from the admins table.
DROP POLICY IF EXISTS "config_initial_insert" ON public.app_config;
