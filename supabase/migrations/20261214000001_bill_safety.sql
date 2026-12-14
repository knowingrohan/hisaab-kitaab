-- Deploy with send-bills. Legacy links have no verifiable statement snapshot
-- and must be reissued instead of disclosing later ledger activity.
ALTER TABLE public.bills
  ADD COLUMN bill_snapshot jsonb,
  ADD COLUMN recipient_phone text,
  ADD COLUMN link_pending_since timestamptz,
  ADD COLUMN link_expiry date;

CREATE OR REPLACE FUNCTION public.get_bill_by_token(p_token text)
RETURNS json LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT (b.bill_snapshot || jsonb_build_object(
    'amount', b.amount, 'pdf_url', b.pdf_url, 'pay_url', b.link_url
  ))::json
  FROM public.bills b JOIN public.customers c ON c.id = b.customer_id
  WHERE b.token = p_token AND b.status IN ('sent_sms', 'sent_whatsapp')
    AND b.bill_snapshot IS NOT NULL AND b.link_status = 'open'
    AND b.pdf_url_expires_at > now()
    AND (b.link_expiry IS NULL OR b.link_expiry > (now() AT TIME ZONE 'Asia/Kolkata')::date)
    AND c.is_active AND c.phone = b.recipient_phone
    AND public.customer_balance(c.id) = b.amount
$$;

-- A restrictive policy also covers administrators with a permissive ALL policy.
-- The import RPC and gateway service still write their own payment sources.
CREATE POLICY payments_manual_insert ON public.payments AS RESTRICTIVE
  FOR INSERT TO authenticated WITH CHECK (
    source = 'staff' AND gateway_payment_id IS NULL AND NOT is_opening
    AND created_by = (SELECT auth.uid())
  );
CREATE POLICY payments_manual_update ON public.payments AS RESTRICTIVE
  FOR UPDATE TO authenticated USING (source = 'staff' AND gateway_payment_id IS NULL AND NOT is_opening)
  WITH CHECK (source = 'staff' AND gateway_payment_id IS NULL AND NOT is_opening);
CREATE POLICY payments_manual_delete ON public.payments AS RESTRICTIVE
  FOR DELETE TO authenticated USING (source = 'staff' AND gateway_payment_id IS NULL AND NOT is_opening);

-- A manual online payment or a late gateway credit also changes the amount
-- owed. record_gateway_payment marks its own bill paid in the same transaction.
DROP TRIGGER payments_cash_cancels_links ON public.payments;
CREATE TRIGGER payments_cancel_links
  AFTER INSERT OR UPDATE OF amount, customer_id, mode ON public.payments
  FOR EACH ROW EXECUTE FUNCTION public.payments_cash_cancels_links();

-- Keep a small reconciliation record, never the signed body or payer details.
CREATE TABLE public.gateway_exceptions (
  gateway_payment_id text PRIMARY KEY,
  reference text NOT NULL,
  amount_text text NOT NULL,
  reason text NOT NULL,
  received_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.gateway_exceptions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.gateway_exceptions FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT ON public.gateway_exceptions TO service_role;

REVOKE UPDATE ON public.payments FROM PUBLIC, anon, authenticated;
GRANT UPDATE (amount, mode, notes, payment_date) ON public.payments TO authenticated;

-- A failed delivery confirmed by Meta can safely be retried. Never clear
-- the guard on an uncertain send (no message ID and no confirmed failure).
CREATE FUNCTION public.reset_failed_delivery()
RETURNS trigger LANGUAGE plpgsql SET search_path = ''
AS $$
BEGIN
  NEW.wa_message_id := NULL;
  NEW.wa_attempted_at := NULL;
  RETURN NEW;
END $$;
REVOKE EXECUTE ON FUNCTION public.reset_failed_delivery() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER reset_failed_delivery BEFORE UPDATE OF status ON public.bills
  FOR EACH ROW WHEN (OLD.status = 'sent_whatsapp' AND NEW.status = 'failed')
  EXECUTE FUNCTION public.reset_failed_delivery();

-- Zoho retrieval requires an ID. Reserve before POST so even a lost response
-- leaves a searchable reference and prevents another POST for that resident.

CREATE FUNCTION public.reserve_bill_link(p_bill uuid, p_expiry date)
RETURNS boolean LANGUAGE plpgsql SET search_path = ''
AS $$
DECLARE resident uuid;
BEGIN
  SELECT customer_id INTO resident FROM public.bills WHERE id = p_bill;
  IF resident IS NULL OR p_expiry IS NULL OR p_expiry <= (now() AT TIME ZONE 'Asia/Kolkata')::date THEN
    RETURN false;
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(resident::text, 1));
  IF EXISTS (SELECT 1 FROM public.bills WHERE customer_id = resident
    AND (link_pending_since IS NOT NULL OR link_status IN ('open','cancel_requested','cancel_failed'))) THEN
    RETURN false;
  END IF;
  UPDATE public.bills SET link_pending_since = now(), link_expiry = p_expiry,
    zoho_link_id = NULL, link_url = NULL, link_status = 'none'
    WHERE id = p_bill AND status = 'sending' AND link_status IN ('none','cancelled')
      AND amount = public.customer_balance(resident);
  RETURN FOUND;
END $$;
REVOKE EXECUTE ON FUNCTION public.reserve_bill_link(uuid,date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reserve_bill_link(uuid,date) TO service_role;

-- On payment, a missing create response no longer needs reconciliation.
CREATE FUNCTION public.clear_paid_reservation() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  NEW.link_pending_since := NULL;
  RETURN NEW;
END $$;
CREATE TRIGGER clear_paid_reservation BEFORE UPDATE ON public.bills
  FOR EACH ROW WHEN (NEW.link_status = 'paid') EXECUTE FUNCTION public.clear_paid_reservation();
