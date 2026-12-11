-- Bulk add residents with opening balances. Admins only; one transaction.
-- Idempotent: an existing active flat in the society is skipped, and opening
-- rows are written only for customers this call inserted.

CREATE OR REPLACE FUNCTION public.import_residents(p_rows jsonb)
RETURNS TABLE (added int, skipped int)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  c_max_rows CONSTANT int := 5000;
  v_row jsonb;
  v_id uuid;
  v_flat text;
  v_balance int;
  v_added int := 0;
BEGIN
  IF NOT public.is_owner() THEN
    RAISE EXCEPTION 'only admins can import residents' USING ERRCODE = '42501';
  END IF;
  IF jsonb_typeof(p_rows) IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'p_rows must be a JSON array' USING ERRCODE = '22023';
  END IF;
  IF jsonb_array_length(p_rows) > c_max_rows THEN
    RAISE EXCEPTION 'at most % rows per import', c_max_rows USING ERRCODE = '22023';
  END IF;

  FOR v_row IN SELECT value FROM jsonb_array_elements(p_rows) LOOP
    v_flat := btrim(v_row->>'flat');
    IF coalesce(v_flat, '') = '' THEN
      RAISE EXCEPTION 'flat is missing' USING ERRCODE = '22023';
    END IF;
    v_balance := coalesce((v_row->>'balance')::int, 0);

    INSERT INTO public.customers (name, flat_number, society_id, phone)
    VALUES (
      coalesce(nullif(btrim(v_row->>'name'), ''), v_flat),
      v_flat,
      (v_row->>'society_id')::uuid,
      v_row->>'phone'
    )
    ON CONFLICT (society_id, lower(trim(flat_number))) WHERE is_active DO NOTHING
    RETURNING id INTO v_id;

    CONTINUE WHEN v_id IS NULL;
    v_added := v_added + 1;

    IF v_balance > 0 THEN
      INSERT INTO public.entries (customer_id, created_by, total_amount, description, is_opening)
      VALUES (v_id, auth.uid(), v_balance, 'Opening balance', true);
    ELSIF v_balance < 0 THEN
      INSERT INTO public.payments (customer_id, created_by, amount, mode, source, is_opening, notes)
      VALUES (v_id, auth.uid(), -v_balance, 'cash', 'opening', true, 'Opening balance');
    END IF;
  END LOOP;

  RETURN QUERY SELECT v_added, jsonb_array_length(p_rows) - v_added;
END $$;

REVOKE ALL ON FUNCTION public.import_residents(jsonb) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.import_residents(jsonb) TO authenticated;
