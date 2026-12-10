-- Gate login codes: only admins and active staff may request one, max 5 per hour.
CREATE TABLE public.login_code_requests (
  id         uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  phone      text        NOT NULL,
  channel    text        NOT NULL CHECK (channel IN ('whatsapp', 'sms')),
  created_at timestamptz NOT NULL DEFAULT now(),
  used_at    timestamptz
);
CREATE INDEX login_code_requests_phone_idx ON public.login_code_requests (phone, created_at DESC);
-- RLS on with no policies: clients cannot read or write; only the functions below touch it.
ALTER TABLE public.login_code_requests ENABLE ROW LEVEL SECURITY;

-- Always returns void so it never reveals whether a number is registered.
CREATE OR REPLACE FUNCTION public.request_login_code(p_phone text, p_channel text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE v_phone text := public.normalize_phone(p_phone);
BEGIN
  IF v_phone IS NULL OR p_channel NOT IN ('whatsapp', 'sms') THEN
    RETURN;
  END IF;
  IF NOT (EXISTS (SELECT 1 FROM public.admins WHERE phone = v_phone)
       OR EXISTS (SELECT 1 FROM public.staff WHERE phone = v_phone AND is_active)) THEN
    RETURN;
  END IF;
  IF (SELECT count(*) FROM public.login_code_requests
       WHERE phone = v_phone AND created_at > now() - interval '1 hour') >= 5 THEN
    RETURN;
  END IF;
  INSERT INTO public.login_code_requests (phone, channel) VALUES (v_phone, p_channel);
END;
$$;
REVOKE ALL ON FUNCTION public.request_login_code(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.request_login_code(text, text) TO anon, authenticated;

-- Consumes the newest unused request from the last 10 minutes and returns its channel, else NULL.
-- One send per request row, so the 5/hour request cap is also the send cap.
CREATE OR REPLACE FUNCTION public.login_channel_for(p_phone text)
RETURNS text
LANGUAGE sql
VOLATILE
SECURITY DEFINER
SET search_path = public
AS $$
  UPDATE public.login_code_requests SET used_at = now()
   WHERE id = (SELECT id FROM public.login_code_requests
                WHERE phone = public.normalize_phone(p_phone)
                  AND used_at IS NULL
                  AND created_at > now() - interval '10 minutes'
                ORDER BY created_at DESC LIMIT 1
                FOR UPDATE SKIP LOCKED)
  RETURNING channel
$$;
REVOKE ALL ON FUNCTION public.login_channel_for(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.login_channel_for(text) TO service_role;
