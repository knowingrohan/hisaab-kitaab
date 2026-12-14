-- Forward only. Deploy together with the client that updates entries in one
-- statement. Older clients that insert their own audit rows will be denied.
-- A rollback must retain the phone and society checks below.

-- Only confirmed, canonical Indian Auth phones can confer a role. Do not
-- normalize a foreign Auth identity into a local Indian mobile number.
CREATE OR REPLACE FUNCTION public.my_phone()
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT phone::text FROM auth.users
  WHERE id = auth.uid() AND phone_confirmed_at IS NOT NULL
    AND phone ~ '^91[6-9][0-9]{9}$'
$$;

-- Preserve the original configured owner, but never grant admin rights via
-- the retired co_owners email list. Clients cannot change the owner UID.
CREATE OR REPLACE FUNCTION public.is_owner()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (SELECT 1 FROM public.admins WHERE phone = public.my_phone())
      OR EXISTS (SELECT 1 FROM public.app_config WHERE owner_uid = auth.uid())
$$;

CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS boolean LANGUAGE sql STABLE SET search_path = ''
AS $$ SELECT public.is_developer() $$;

-- A staff row's cached user_id can outlive its phone assignment. Require
-- both to match for every policy, even before the new number first logs in.
CREATE OR REPLACE FUNCTION public.my_staff_id()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT id FROM public.staff
  WHERE is_active AND user_id = auth.uid() AND phone = public.my_phone()
$$;

CREATE OR REPLACE FUNCTION public.is_active_staff()
RETURNS boolean LANGUAGE sql STABLE SET search_path = ''
AS $$ SELECT public.my_staff_id() IS NOT NULL $$;

CREATE OR REPLACE FUNCTION public.my_staff_society()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$ SELECT society_id FROM public.staff WHERE id = public.my_staff_id() $$;

CREATE OR REPLACE FUNCTION public.has_staff_permission(perm text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.staff
    WHERE id = public.my_staff_id() AND permissions -> perm = 'true'::jsonb
      -- Billing grants access to statements, PDFs and private bearer links.
      AND (perm <> 'send_bills' OR permissions -> 'view_entries' = 'true'::jsonb)
  )
$$;

ALTER POLICY staff_read_own ON public.staff USING (id = (SELECT public.my_staff_id()));
ALTER POLICY societies_authenticated_read ON public.societies
  USING (id = (SELECT public.my_staff_society()));
ALTER POLICY config_authenticated_read ON public.app_config
  USING ((SELECT public.is_owner()) OR (SELECT public.is_active_staff()));
ALTER POLICY config_owner_update ON public.app_config
  USING ((SELECT public.is_owner())) WITH CHECK ((SELECT public.is_owner()));
CREATE POLICY config_admin_insert ON public.app_config FOR INSERT TO authenticated
  WITH CHECK ((SELECT public.is_owner()) AND owner_uid IS NULL);

REVOKE INSERT, UPDATE ON public.app_config FROM PUBLIC, anon, authenticated;
GRANT INSERT (id, owner_name, business_name, upi_id, phone, threshold_amount,
              language, whatsapp_template, app_lock_enabled, updated_at),
      UPDATE (id, owner_name, business_name, upi_id, phone, threshold_amount,
              language, whatsapp_template, app_lock_enabled, updated_at)
  ON public.app_config TO authenticated;

-- Legacy resident accounts are not an MVP role. Permissive self-read policies
-- otherwise override staff society boundaries and even survive deactivation.
DROP POLICY customers_self_read ON public.customers;
DROP POLICY entries_customer_read ON public.entries;
DROP POLICY payments_customer_read ON public.payments;
DROP POLICY entry_edits_customer_read ON public.entry_edits;
REVOKE EXECUTE ON FUNCTION public.my_customer_id() FROM PUBLIC, anon, authenticated;

-- Use the same role precedence as get_my_role, even if a staff phone was
-- reassigned or an admin also appears in staff.
CREATE OR REPLACE FUNCTION public.ledger_actor_name()
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT COALESCE(
    (SELECT name FROM public.admins WHERE phone = public.my_phone()),
    (SELECT name FROM public.staff WHERE id = public.my_staff_id()),
    (SELECT owner_name FROM public.app_config WHERE owner_uid = auth.uid())
  )
$$;
REVOKE EXECUTE ON FUNCTION public.ledger_actor_name() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.customers_set_created_by_name()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    NEW.created_by := OLD.created_by;
    NEW.created_by_name := OLD.created_by_name;
  ELSE
    NEW.created_by := auth.uid();
    NEW.created_by_name := public.ledger_actor_name();
  END IF;
  RETURN NEW;
END $$;

-- The authoritative before/after values come from the locked entry row.
-- Import is a privileged RPC. Normal clients cannot manufacture opening
-- balances, change an entry's author or rewrite its edit history.
DROP TRIGGER on_entry_edit_inserted ON public.entry_edits;
DROP FUNCTION public.increment_entry_edit_count();
DROP POLICY entry_edits_owner_all ON public.entry_edits;
CREATE POLICY entry_edits_owner_read ON public.entry_edits FOR SELECT TO authenticated
  USING ((SELECT public.is_owner()));
REVOKE INSERT, UPDATE, DELETE ON public.entry_edits FROM PUBLIC, anon, authenticated;
REVOKE UPDATE ON public.entries FROM PUBLIC, anon, authenticated;
GRANT UPDATE (total_amount, description, entry_date) ON public.entries TO authenticated;
CREATE POLICY entries_client_origin ON public.entries AS RESTRICTIVE FOR INSERT TO authenticated
  WITH CHECK (created_by = (SELECT auth.uid()) AND NOT is_opening AND edit_count = 0);

CREATE FUNCTION public.audit_entry_change()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.entry_edits
    (entry_id, edited_by, edited_by_name, amount_before, amount_after,
     description_before, description_after, date_before, date_after)
  VALUES
    (OLD.id, auth.uid(), public.ledger_actor_name(), OLD.total_amount, NEW.total_amount,
     OLD.description, NEW.description, OLD.entry_date, NEW.entry_date);
  NEW.edit_count := OLD.edit_count + 1;
  RETURN NEW;
END $$;
REVOKE EXECUTE ON FUNCTION public.audit_entry_change() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER audit_entry_change BEFORE UPDATE ON public.entries
  FOR EACH ROW WHEN (
    auth.uid() IS NOT NULL AND
    (OLD.total_amount, OLD.description, OLD.entry_date)
      IS DISTINCT FROM (NEW.total_amount, NEW.description, NEW.entry_date)
  ) EXECUTE FUNCTION public.audit_entry_change();

-- Serialize the count and insert per eligible phone. Invalid channels,
-- including NULL, always have the same void result for all callers.
CREATE OR REPLACE FUNCTION public.request_login_code(p_phone text, p_channel text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_phone text := public.normalize_phone(p_phone);
BEGIN
  IF v_phone IS NULL OR p_channel IS NULL OR p_channel NOT IN ('whatsapp', 'sms') THEN
    RETURN;
  END IF;
  IF NOT (EXISTS (SELECT 1 FROM public.admins WHERE phone = v_phone)
       OR EXISTS (SELECT 1 FROM public.staff WHERE phone = v_phone AND is_active)) THEN
    RETURN;
  END IF;
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_phone, 0));
  IF (SELECT count(*) FROM public.login_code_requests
       WHERE phone = v_phone AND created_at > now() - interval '1 hour') < 5 THEN
    INSERT INTO public.login_code_requests (phone, channel) VALUES (v_phone, p_channel);
  END IF;
END $$;

-- A queued request must not survive removal of the last eligible role.
CREATE OR REPLACE FUNCTION public.login_channel_for(p_phone text)
RETURNS text LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = ''
AS $$
  UPDATE public.login_code_requests SET used_at = now()
  WHERE id = (
    SELECT r.id FROM public.login_code_requests r
    WHERE r.phone = public.normalize_phone(p_phone) AND r.used_at IS NULL
      AND r.created_at > now() - interval '10 minutes'
      AND (EXISTS (SELECT 1 FROM public.admins a WHERE a.phone = r.phone)
        OR EXISTS (SELECT 1 FROM public.staff s WHERE s.phone = r.phone AND s.is_active))
    ORDER BY r.created_at DESC LIMIT 1 FOR UPDATE OF r SKIP LOCKED
  )
  RETURNING channel
$$;
