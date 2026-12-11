-- Zoho payment confirmations: each gateway payment is recorded exactly once, against the bill's customer.

-- Returns 'recorded', 'duplicate' (this gateway payment id is already in payments) or 'unknown_reference'.
-- Records even when the bill's link was cancelled or cash was already taken: the money arrived,
-- so the balance may go negative (an advance).
CREATE OR REPLACE FUNCTION public.record_gateway_payment(
  p_reference text, p_gateway_payment_id text, p_amount int, p_paid_on date)
RETURNS text
LANGUAGE plpgsql SET search_path = public
AS $$
DECLARE
  v_customer uuid;
  v_bill     uuid;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 OR coalesce(p_gateway_payment_id, '') = '' OR p_paid_on IS NULL THEN
    RAISE EXCEPTION 'invalid gateway payment' USING ERRCODE = '22023';
  END IF;
  SELECT id, customer_id INTO v_bill, v_customer FROM public.bills WHERE reference = p_reference;
  IF NOT FOUND THEN RETURN 'unknown_reference'; END IF;

  INSERT INTO public.payments (customer_id, amount, mode, source, gateway_payment_id, payment_date, created_by)
  VALUES (v_customer, p_amount, 'online', 'gateway', p_gateway_payment_id, p_paid_on, NULL)
  ON CONFLICT (gateway_payment_id) DO NOTHING;
  IF NOT FOUND THEN RETURN 'duplicate'; END IF;

  UPDATE public.bills SET link_status = 'paid' WHERE id = v_bill;
  RETURN 'recorded';
END $$;

-- 'paid' is final: a worker cancel result that lands after the payment must not overwrite it.
CREATE OR REPLACE FUNCTION public.bills_keep_paid()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.link_status = 'paid' THEN NEW.link_status := 'paid'; END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER bills_keep_paid BEFORE UPDATE OF link_status ON public.bills
  FOR EACH ROW WHEN (OLD.link_status = 'paid') EXECUTE FUNCTION public.bills_keep_paid();

REVOKE EXECUTE ON FUNCTION public.record_gateway_payment(text, text, int, date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.record_gateway_payment(text, text, int, date) TO service_role;
