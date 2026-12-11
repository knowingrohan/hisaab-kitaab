-- Billing: batches, bills, idempotent start, worker claim queue, cash cancels open links, cron.

CREATE EXTENSION IF NOT EXISTS pg_net;
CREATE EXTENSION IF NOT EXISTS pg_cron;

CREATE TABLE public.bill_batches (
  id                uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  client_request_id uuid        NOT NULL UNIQUE,
  created_by        uuid        DEFAULT auth.uid(),
  society_id        uuid        REFERENCES public.societies,
  threshold         int         NOT NULL,
  created_at        timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.bills (
  id                 uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  batch_id           uuid        REFERENCES public.bill_batches,
  customer_id        uuid        NOT NULL REFERENCES public.customers,
  amount             int         NOT NULL CHECK (amount > 0),
  reference          text        NOT NULL UNIQUE
                                 DEFAULT 'HK' || upper(encode(extensions.gen_random_bytes(6), 'hex')),
  token              text        NOT NULL UNIQUE DEFAULT encode(extensions.gen_random_bytes(24), 'hex'),
  status             text        NOT NULL CHECK (status IN
                                 ('queued', 'sending', 'sent_whatsapp', 'sent_sms', 'failed', 'skipped')),
  failure_reason     text,
  link_status        text        NOT NULL DEFAULT 'none' CHECK (link_status IN
                                 ('none', 'open', 'cancel_requested', 'cancelled', 'cancel_failed', 'paid')),
  zoho_link_id       text,
  link_url           text,
  pdf_path           text,
  pdf_url            text,
  pdf_url_expires_at timestamptz,
  wa_message_id      text        UNIQUE,
  wa_attempted_at    timestamptz,
  sms_sent_at        timestamptz,
  cancel_attempts    int         NOT NULL DEFAULT 0,
  attempts           int         NOT NULL DEFAULT 0,
  created_at         timestamptz NOT NULL DEFAULT now(),
  updated_at         timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX bills_queue_idx    ON public.bills (status, created_at);
CREATE INDEX bills_customer_idx ON public.bills (customer_id, created_at);
CREATE INDEX bills_batch_idx    ON public.bills (batch_id);

CREATE OR REPLACE FUNCTION public.bills_touch_updated_at()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END $$;

CREATE TRIGGER bills_updated_at BEFORE UPDATE ON public.bills
  FOR EACH ROW EXECUTE FUNCTION public.bills_touch_updated_at();

-- Reads: admins all, staff their own society. No client writes (RPCs only).
ALTER TABLE public.bill_batches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bills        ENABLE ROW LEVEL SECURITY;

CREATE POLICY "bill_batches_read" ON public.bill_batches
  FOR SELECT TO authenticated
  USING (public.is_owner() OR (public.is_active_staff() AND public.has_staff_permission('send_bills')
                                AND society_id = public.my_staff_society()));

CREATE POLICY "bills_read" ON public.bills
  FOR SELECT TO authenticated
  USING (public.is_owner() OR (public.is_active_staff() AND public.has_staff_permission('send_bills')
                                AND public.customer_in_my_society(customer_id)));

-- Raises unless the caller may bill this scope. A NULL society with no customer means all societies.
CREATE OR REPLACE FUNCTION public.assert_can_bill(p_society uuid, p_customer uuid DEFAULT NULL)
RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  IF public.is_owner() THEN RETURN; END IF;
  IF public.is_active_staff() AND public.has_staff_permission('send_bills')
     AND public.my_staff_society() IS NOT NULL
     AND (p_society IS NOT NULL OR p_customer IS NOT NULL)
     AND (p_society IS NULL OR p_society = public.my_staff_society())
     AND (p_customer IS NULL OR public.customer_in_my_society(p_customer)) THEN
    RETURN;
  END IF;
  RAISE EXCEPTION 'not allowed to send bills here' USING ERRCODE = '42501';
END $$;

-- Asks the send-bills function to run, if there is work and the vault holds its URL and key.
CREATE OR REPLACE FUNCTION public.kick_send_bills()
RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_url text := (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'project_url');
  v_key text := (SELECT decrypted_secret FROM vault.decrypted_secrets WHERE name = 'service_role_key');
BEGIN
  IF v_url IS NULL OR v_key IS NULL THEN
    RAISE WARNING 'send-bills not kicked: vault secrets project_url/service_role_key missing';
    RETURN NULL;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.bills
                 WHERE status IN ('queued', 'sending') OR link_status = 'cancel_requested') THEN
    RETURN NULL;
  END IF;
  RETURN net.http_post(
    url     := v_url || '/functions/v1/send-bills',
    headers := jsonb_build_object('Authorization', 'Bearer ' || v_key, 'Content-Type', 'application/json'),
    body    := '{}'::jsonb
  );
END $$;

CREATE OR REPLACE FUNCTION public.start_bill_batch(
  p_client_request_id uuid, p_society uuid DEFAULT NULL, p_customer uuid DEFAULT NULL)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_batch     uuid;
  v_threshold int;
  v_society   uuid := p_society;
BEGIN
  PERFORM public.assert_can_bill(p_society, p_customer);

  -- ponytail: one global lock so two overlapping batches can't bill the same resident twice.
  PERFORM pg_advisory_xact_lock(hashtext('start_bill_batch'));

  SELECT id INTO v_batch FROM public.bill_batches WHERE client_request_id = p_client_request_id;
  IF v_batch IS NOT NULL THEN RETURN v_batch; END IF;

  IF p_customer IS NOT NULL THEN
    v_threshold := 1;
    v_society := (SELECT society_id FROM public.customers WHERE id = p_customer);
  ELSE
    v_threshold := GREATEST(1, COALESCE((SELECT threshold_amount FROM public.app_config LIMIT 1), 200));
  END IF;

  INSERT INTO public.bill_batches (client_request_id, society_id, threshold)
  VALUES (p_client_request_id, v_society, v_threshold)
  RETURNING id INTO v_batch;

  INSERT INTO public.bills (batch_id, customer_id, amount, status, failure_reason)
  SELECT v_batch, cb.customer_id, cb.balance,
         CASE WHEN cb.phone IS NULL THEN 'skipped'
              WHEN recent.customer_id IS NOT NULL THEN 'skipped'
              ELSE 'queued' END,
         CASE WHEN cb.phone IS NULL THEN 'No phone number'
              WHEN recent.customer_id IS NOT NULL THEN 'Billed in the last 24 hours' END
  FROM public.customer_balances cb
  LEFT JOIN LATERAL (
    SELECT b.customer_id FROM public.bills b
    WHERE b.customer_id = cb.customer_id
      AND b.status NOT IN ('skipped', 'failed')
      AND b.created_at > now() - interval '24 hours'
    LIMIT 1
  ) recent ON true
  WHERE cb.balance >= v_threshold
    AND (p_customer IS NULL OR cb.customer_id = p_customer)
    AND (p_society  IS NULL OR cb.society_id  = p_society);

  PERFORM public.kick_send_bills();
  RETURN v_batch;
END $$;

CREATE OR REPLACE FUNCTION public.retry_failed_bills(p_batch uuid)
RETURNS int
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE
  v_society uuid;
  v_count   int;
BEGIN
  SELECT society_id INTO v_society FROM public.bill_batches WHERE id = p_batch;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'no such batch' USING ERRCODE = 'P0002';
  END IF;
  PERFORM public.assert_can_bill(v_society);

  UPDATE public.bills b SET status = 'skipped', failure_reason = 'Billed again since'
  WHERE b.batch_id = p_batch AND b.status = 'failed'
    AND EXISTS (SELECT 1 FROM public.bills n
                WHERE n.customer_id = b.customer_id AND n.created_at > b.created_at
                  AND n.status NOT IN ('skipped', 'failed'));

  UPDATE public.bills SET status = 'queued', failure_reason = NULL, attempts = 0
  WHERE batch_id = p_batch AND status = 'failed';
  GET DIAGNOSTICS v_count = ROW_COUNT;

  IF v_count > 0 THEN PERFORM public.kick_send_bills(); END IF;
  RETURN v_count;
END $$;

-- Worker: re-queue stale sends (or fail them after 3 attempts), then claim queued bills.
CREATE OR REPLACE FUNCTION public.claim_bills(p_limit int)
RETURNS SETOF public.bills
LANGUAGE plpgsql SET search_path = public
AS $$
BEGIN
  UPDATE public.bills
  SET status = CASE WHEN attempts < 3 THEN 'queued' ELSE 'failed' END,
      failure_reason = CASE WHEN attempts < 3 THEN failure_reason ELSE 'Timed out while sending' END
  WHERE status = 'sending' AND updated_at < now() - interval '10 minutes';

  RETURN QUERY
  WITH c AS MATERIALIZED (
    SELECT id FROM public.bills WHERE status = 'queued'
    ORDER BY created_at LIMIT COALESCE(p_limit, 20)
    FOR UPDATE SKIP LOCKED
  )
  UPDATE public.bills b SET status = 'sending', attempts = b.attempts + 1
  FROM c WHERE b.id = c.id
  RETURNING b.*;
END $$;

CREATE OR REPLACE FUNCTION public.bill_batch_summary(p_batch uuid)
RETURNS TABLE (status text, count int, total int)
LANGUAGE sql STABLE
AS $$
  SELECT b.status, count(*)::int, sum(b.amount)::int
  FROM public.bills b WHERE b.batch_id = p_batch
  GROUP BY b.status
$$;

-- Once-only SMS guard shared by send-bills and the WhatsApp status webhook.
CREATE OR REPLACE FUNCTION public.mark_sms_sent(p_bill uuid)
RETURNS boolean
LANGUAGE plpgsql SET search_path = public
AS $$
BEGIN
  UPDATE public.bills SET sms_sent_at = now() WHERE id = p_bill AND sms_sent_at IS NULL;
  RETURN FOUND;
END $$;

-- Once-only WhatsApp guard: a send whose outcome is unknown (crash, timeout) is never repeated.
CREATE OR REPLACE FUNCTION public.mark_wa_attempted(p_bill uuid)
RETURNS boolean
LANGUAGE plpgsql SET search_path = public
AS $$
BEGIN
  UPDATE public.bills SET wa_attempted_at = now() WHERE id = p_bill AND wa_attempted_at IS NULL;
  RETURN FOUND;
END $$;

-- Cash taken by staff: the open payment link must be cancelled by the worker. A bill still
-- 'sending' (no live link yet) is flagged too; the worker sets 'open' only WHERE link_status
-- IN ('none', 'cancelled') and otherwise cancels the link it just made.
CREATE OR REPLACE FUNCTION public.payments_cash_cancels_links()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  UPDATE public.bills SET link_status = 'cancel_requested'
  WHERE customer_id = NEW.customer_id
    AND (link_status = 'open' OR (link_status IN ('none', 'cancelled') AND status = 'sending'));
  RETURN NEW;
END $$;

CREATE TRIGGER payments_cash_cancels_links
  AFTER INSERT OR UPDATE OF mode ON public.payments
  FOR EACH ROW WHEN (NEW.mode = 'cash')
  EXECUTE FUNCTION public.payments_cash_cancels_links();

-- Grants: clients call start/retry/summary; only the service role works the queue.
REVOKE EXECUTE ON FUNCTION public.assert_can_bill(uuid, uuid),
                           public.kick_send_bills(),
                           public.claim_bills(int),
                           public.mark_sms_sent(uuid),
                           public.mark_wa_attempted(uuid),
                           public.start_bill_batch(uuid, uuid, uuid),
                           public.retry_failed_bills(uuid),
                           public.bill_batch_summary(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.start_bill_batch(uuid, uuid, uuid),
                          public.retry_failed_bills(uuid),
                          public.bill_batch_summary(uuid)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.claim_bills(int), public.mark_sms_sent(uuid), public.mark_wa_attempted(uuid),
                          public.kick_send_bills()
  TO service_role;
REVOKE ALL ON public.bills, public.bill_batches FROM anon, authenticated;
GRANT SELECT ON public.bills, public.bill_batches TO authenticated;
GRANT ALL ON public.bills, public.bill_batches TO service_role;

-- Private bucket for bill PDFs (served via signed URLs).
INSERT INTO storage.buckets (id, name, public) VALUES ('bills', 'bills', false)
ON CONFLICT (id) DO NOTHING;

-- Every minute: drain the queue. URL and key come from the vault (project_url, service_role_key).
SELECT cron.schedule('send-bills', '* * * * *', 'select public.kick_send_bills()');
