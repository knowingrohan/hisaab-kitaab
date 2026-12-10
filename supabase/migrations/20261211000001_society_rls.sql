-- Staff see and write only their own society. Staff with no society match nothing
-- (NULL = x is never true) and no OR clause reopens access.

CREATE OR REPLACE FUNCTION public.my_staff_society()
RETURNS uuid
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT society_id FROM public.staff
  WHERE user_id = auth.uid() AND is_active = true
  LIMIT 1
$$;

-- True when the customer belongs to the signed-in staff member's society.
-- SECURITY DEFINER so it ignores customers RLS (e.g. inactive customers keep their history).
CREATE OR REPLACE FUNCTION public.customer_in_my_society(p_customer_id uuid)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.customers
    WHERE id = p_customer_id AND society_id = public.my_staff_society()
  )
$$;

-- Resident self-registration is hidden.
DROP POLICY IF EXISTS "customers_self_register" ON public.customers;

-- customers
DROP POLICY IF EXISTS "customers_staff_read" ON public.customers;
CREATE POLICY "customers_staff_read" ON public.customers
  FOR SELECT TO authenticated
  USING (
    public.is_active_staff() AND is_active = true
    AND society_id = public.my_staff_society()
  );

DROP POLICY IF EXISTS "customers_staff_insert" ON public.customers;
CREATE POLICY "customers_staff_insert" ON public.customers
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_active_staff()
    AND public.has_staff_permission('add_customers')
    AND society_id = public.my_staff_society()
  );

DROP POLICY IF EXISTS "customers_staff_update" ON public.customers;
CREATE POLICY "customers_staff_update" ON public.customers
  FOR UPDATE TO authenticated
  USING (
    public.is_active_staff()
    AND public.has_staff_permission('edit_customers')
    AND society_id = public.my_staff_society()
  )
  WITH CHECK (
    public.is_active_staff()
    AND public.has_staff_permission('edit_customers')
    AND society_id = public.my_staff_society()
  );

-- entries
DROP POLICY IF EXISTS "entries_staff_read" ON public.entries;
CREATE POLICY "entries_staff_read" ON public.entries
  FOR SELECT TO authenticated
  USING (
    public.is_active_staff()
    AND public.has_staff_permission('view_entries')
    AND public.customer_in_my_society(customer_id)
  );

DROP POLICY IF EXISTS "entries_staff_insert" ON public.entries;
CREATE POLICY "entries_staff_insert" ON public.entries
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_active_staff()
    AND created_by = auth.uid()
    AND public.customer_in_my_society(customer_id)
  );

DROP POLICY IF EXISTS "entries_staff_update_own" ON public.entries;
CREATE POLICY "entries_staff_update_own" ON public.entries
  FOR UPDATE TO authenticated
  USING (
    public.is_active_staff() AND created_by = auth.uid()
    AND public.customer_in_my_society(customer_id)
  )
  WITH CHECK (
    public.is_active_staff() AND created_by = auth.uid()
    AND public.customer_in_my_society(customer_id)
  );

-- payments
DROP POLICY IF EXISTS "payments_staff_read" ON public.payments;
CREATE POLICY "payments_staff_read" ON public.payments
  FOR SELECT TO authenticated
  USING (
    public.is_active_staff()
    AND public.has_staff_permission('view_entries')
    AND public.customer_in_my_society(customer_id)
  );

DROP POLICY IF EXISTS "payments_staff_insert" ON public.payments;
CREATE POLICY "payments_staff_insert" ON public.payments
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_active_staff()
    AND created_by = auth.uid()
    AND public.customer_in_my_society(customer_id)
  );

DROP POLICY IF EXISTS "payments_staff_update_own" ON public.payments;
CREATE POLICY "payments_staff_update_own" ON public.payments
  FOR UPDATE TO authenticated
  USING (
    public.is_active_staff() AND created_by = auth.uid()
    AND public.customer_in_my_society(customer_id)
  )
  WITH CHECK (
    public.is_active_staff() AND created_by = auth.uid()
    AND public.customer_in_my_society(customer_id)
  );

-- entry_edits
DROP POLICY IF EXISTS "entry_edits_staff_read" ON public.entry_edits;
CREATE POLICY "entry_edits_staff_read" ON public.entry_edits
  FOR SELECT TO authenticated
  USING (
    public.is_active_staff()
    AND entry_id IN (
      SELECT id FROM public.entries WHERE public.customer_in_my_society(customer_id)
    )
  );

-- Staff permission: send_bills (default false).
ALTER TABLE public.staff ALTER COLUMN permissions SET DEFAULT '{
  "view_entries":    true,
  "send_reminders":  false,
  "add_customers":   false,
  "edit_customers":  false,
  "view_invoices":   false,
  "call_customer":   true,
  "whatsapp":        true,
  "sms":             false,
  "send_bills":      false
}'::jsonb;

UPDATE public.staff
SET permissions = permissions || '{"send_bills": false}'
WHERE NOT permissions ? 'send_bills';
