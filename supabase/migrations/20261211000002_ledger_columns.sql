-- Ledger columns, phone/creator triggers, balance view and report function.

ALTER TABLE public.entries  ADD COLUMN is_opening boolean NOT NULL DEFAULT false;
ALTER TABLE public.payments ADD COLUMN is_opening boolean NOT NULL DEFAULT false;
ALTER TABLE public.payments
  ADD COLUMN source text NOT NULL DEFAULT 'staff' CHECK (source IN ('staff', 'gateway', 'opening')),
  ADD COLUMN gateway_payment_id text UNIQUE;

ALTER TABLE public.payments ALTER COLUMN created_by DROP NOT NULL;
ALTER TABLE public.payments
  ADD CONSTRAINT payments_created_by_required CHECK (source = 'gateway' OR created_by IS NOT NULL);

ALTER TABLE public.customers
  ADD COLUMN created_by uuid DEFAULT auth.uid(),
  ADD COLUMN created_by_name text;

-- Normalise existing phones before the validating trigger exists; unparseable become NULL.
UPDATE public.customers SET phone = public.normalize_phone(phone) WHERE phone IS NOT NULL;

CREATE OR REPLACE FUNCTION public.customers_before_insert_update()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.phone IS NOT NULL THEN
    IF btrim(NEW.phone) = '' THEN
      NEW.phone := NULL;
    ELSE
      NEW.phone := public.normalize_phone(NEW.phone);
      IF NEW.phone IS NULL THEN
        RAISE EXCEPTION 'invalid Indian mobile number';
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER customers_normalize_phone
  BEFORE INSERT OR UPDATE OF phone ON public.customers
  FOR EACH ROW EXECUTE FUNCTION public.customers_before_insert_update();

CREATE OR REPLACE FUNCTION public.customers_set_created_by_name()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  NEW.created_by_name := COALESCE(
    (SELECT name FROM public.staff  WHERE user_id = auth.uid()),
    (SELECT name FROM public.admins WHERE phone = public.my_phone())
  );
  RETURN NEW;
END $$;

CREATE TRIGGER customers_created_by_name
  BEFORE INSERT ON public.customers
  FOR EACH ROW EXECUTE FUNCTION public.customers_set_created_by_name();

CREATE UNIQUE INDEX customers_society_flat_uniq
  ON customers (society_id, lower(trim(flat_number))) WHERE is_active;

CREATE VIEW public.customer_balances WITH (security_invoker = true) AS
SELECT
  c.id AS customer_id, c.name, c.flat_number, c.society_id, s.name AS society_name,
  c.phone, c.created_by_name,
  COALESCE(e.total, 0)::int AS total_gave,
  COALESCE(p.total, 0)::int AS total_got,
  (COALESCE(e.total, 0) - COALESCE(p.total, 0))::int AS balance,
  GREATEST(e.last_date, p.last_date) AS last_activity,
  c.created_at
FROM public.customers c
JOIN public.societies s ON s.id = c.society_id
LEFT JOIN (SELECT customer_id, sum(total_amount) AS total, max(entry_date) AS last_date
           FROM public.entries GROUP BY customer_id) e ON e.customer_id = c.id
LEFT JOIN (SELECT customer_id, sum(amount) AS total, max(payment_date) AS last_date
           FROM public.payments GROUP BY customer_id) p ON p.customer_id = c.id
WHERE c.is_active;

CREATE OR REPLACE FUNCTION public.customer_balance(p_customer uuid)
RETURNS int
LANGUAGE sql STABLE
AS $$
  SELECT (COALESCE((SELECT sum(total_amount) FROM public.entries  WHERE customer_id = p_customer), 0)
        - COALESCE((SELECT sum(amount)       FROM public.payments WHERE customer_id = p_customer), 0))::int
$$;

CREATE OR REPLACE FUNCTION public.ledger_report(p_from date, p_to date, p_society uuid DEFAULT NULL)
RETURNS TABLE (kind text, customer_id uuid, name text, flat_number text, society_name text,
               amount int, on_date date, note text)
LANGUAGE sql STABLE
AS $$
  SELECT r.kind, c.id, c.name, c.flat_number, s.name, r.amount, r.on_date, r.note
  FROM (
    SELECT 'entry'::text AS kind, customer_id, total_amount AS amount, entry_date AS on_date, description AS note
      FROM public.entries WHERE NOT is_opening
    UNION ALL
    SELECT 'payment', customer_id, amount, payment_date, notes
      FROM public.payments WHERE NOT is_opening
  ) r
  JOIN public.customers c ON c.id = r.customer_id
  JOIN public.societies s ON s.id = c.society_id
  WHERE r.on_date BETWEEN p_from AND p_to
    AND (p_society IS NULL OR c.society_id = p_society)
  ORDER BY r.on_date, c.name
$$;

GRANT SELECT ON public.customer_balances TO authenticated;
GRANT EXECUTE ON FUNCTION public.customer_balance(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.ledger_report(date, date, uuid) TO authenticated;
