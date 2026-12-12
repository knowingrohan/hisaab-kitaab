-- Public bill page: one bill by its secret token, for anon. Rows match the PDF's billRows():
-- the ledger since the balance was last zero or below, with a running balance.

CREATE OR REPLACE FUNCTION public.get_bill_by_token(p_token text)
RETURNS json
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  WITH b AS (
    SELECT * FROM public.bills WHERE token = p_token
  ),
  items AS (
    SELECT e.entry_date AS d, e.created_at, 0 AS kind, e.description AS note, e.total_amount AS gave, 0 AS got
    FROM public.entries e JOIN b ON e.customer_id = b.customer_id
    UNION ALL
    SELECT p.payment_date, p.created_at, 1, p.notes, 0, p.amount
    FROM public.payments p JOIN b ON p.customer_id = b.customer_id
  ),
  run AS (
    SELECT *, sum(gave - got) OVER w AS running, row_number() OVER w AS n
    FROM items WINDOW w AS (ORDER BY d, created_at, kind ROWS UNBOUNDED PRECEDING)
  ),
  kept AS (
    SELECT * FROM run WHERE n > COALESCE((SELECT max(n) FROM run WHERE running <= 0), 0)
  )
  SELECT json_build_object(
    'business', COALESCE((SELECT business_name FROM public.app_config LIMIT 1), 'Santhe Ledger'),
    'society',  s.name,
    'flat',     c.flat_number,
    'name',     c.name,
    'amount',   b.amount,
    'rows',     COALESCE((SELECT json_agg(json_build_object('date', d, 'note', note, 'gave', gave,
                                                            'got', got, 'running', running) ORDER BY n)
                          FROM kept), '[]'::json),
    'pdf_url',  CASE WHEN b.pdf_url_expires_at > now() THEN b.pdf_url END,
    'pay_url',  CASE WHEN b.link_status = 'open' THEN b.link_url END
  )
  FROM b
  JOIN public.customers c ON c.id = b.customer_id
  LEFT JOIN public.societies s ON s.id = c.society_id
$$;

REVOKE EXECUTE ON FUNCTION public.get_bill_by_token(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_bill_by_token(text) TO anon, authenticated;
