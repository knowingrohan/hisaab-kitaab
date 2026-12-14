begin;
select plan(43);

-- Test society T with four residents: 600 (phone), 150 (phone), 300 (no phone), 400 (billed 2 h ago).
insert into societies (id, name, sort_order) values ('60000000-0000-0000-0000-000000000001', 'Bill Test', 99);
insert into customers (id, name, flat_number, society_id, phone) values
  ('61000000-0000-0000-0000-000000000001', 'Six Hundred', 'T-1', '60000000-0000-0000-0000-000000000001', '9800000001'),
  ('61000000-0000-0000-0000-000000000002', 'One Fifty',   'T-2', '60000000-0000-0000-0000-000000000001', '9800000002'),
  ('61000000-0000-0000-0000-000000000003', 'No Phone',    'T-3', '60000000-0000-0000-0000-000000000001', null),
  ('61000000-0000-0000-0000-000000000004', 'Billed',      'T-4', '60000000-0000-0000-0000-000000000001', '9800000004');
insert into entries (customer_id, created_by, total_amount, entry_date)
select id, '00000000-0000-0000-0000-000000000000', amt, current_date
from (values ('61000000-0000-0000-0000-000000000001'::uuid, 600), ('61000000-0000-0000-0000-000000000002'::uuid, 150),
             ('61000000-0000-0000-0000-000000000003'::uuid, 300), ('61000000-0000-0000-0000-000000000004'::uuid, 400)) v(id, amt);
insert into bills (customer_id, amount, status, link_status, created_at)
values ('61000000-0000-0000-0000-000000000004', 400, 'sent_whatsapp', 'open', now() - interval '2 hours');
update app_config set threshold_amount = 200;
select vault.create_secret('http://127.0.0.1:54321', 'project_url')
  where not exists (select 1 from vault.secrets where name = 'project_url');
select vault.create_secret('test-key', 'service_role_key')
  where not exists (select 1 from vault.secrets where name = 'service_role_key');
select set_config('t.q0', (select count(*) from net.http_request_queue)::text, true);

-- Admin starts a batch for society T.
select tests.as_user('919999900002');
select set_config('t.b1', start_bill_batch('70000000-0000-0000-0000-000000000001',
  '60000000-0000-0000-0000-000000000001')::text, true);
select results_eq(
  $$select c.flat_number, b.status, b.amount, coalesce(b.failure_reason, '')
    from bills b join customers c on c.id = b.customer_id
    where b.batch_id = current_setting('t.b1')::uuid order by c.flat_number$$,
  $$values ('T-1'::text, 'queued'::text, 600, ''::text),
           ('T-3', 'skipped', 300, 'No phone number'),
           ('T-4', 'skipped', 400, 'Billed in the last 24 hours')$$,
  'batch queues 600, skips no-phone and recently billed, ignores below threshold');
select is(start_bill_batch('70000000-0000-0000-0000-000000000001', '60000000-0000-0000-0000-000000000001'),
  current_setting('t.b1')::uuid, 'same client request id returns the same batch');
select is((select count(*) from bills where customer_id::text like '61000000%'), 4::bigint,
  'repeat call creates no new bills');
select is(current_setting('t.q0')::bigint + 1, (select count(*) from net.http_request_queue), 'worker kicked once');
select results_eq(
  $$select status, count, total from bill_batch_summary(current_setting('t.b1')::uuid) order by status$$,
  $$values ('queued'::text, 1, 600), ('skipped', 2, 700)$$, 'batch summary');
select is((select count(*) from bills where customer_id::text like '61000000%'), 4::bigint, 'admin reads bills');
select throws_ok($$insert into bills (customer_id, amount, status) values
  ('61000000-0000-0000-0000-000000000002', 1, 'queued')$$, '42501', null, 'admin cannot insert bills directly');
select tests.reset_role();

-- Staff A (society Klassik).
select tests.as_user('919999900011'); select is(get_my_role(), 'staff', 'staff A linked');
select throws_ok($$select start_bill_batch(gen_random_uuid(), '10000000-0000-0000-0000-000000000001')$$,
  '42501', null, 'staff without send_bills cannot start a batch');
select tests.reset_role();
update staff set permissions = permissions || '{"send_bills": true, "view_entries": false}' where phone = '919999900011';
select tests.as_user('919999900011');
select throws_ok($$select start_bill_batch(gen_random_uuid(), '10000000-0000-0000-0000-000000000001')$$,
  '42501', null, 'staff without ledger access cannot bill');
select tests.reset_role();
update staff set permissions = permissions || '{"send_bills": true, "view_entries": true}' where phone = '919999900011';
select tests.as_user('919999900011');
select ok(has_staff_permission('send_bills'), 'staff with both permissions can bill');
select throws_ok($$select start_bill_batch(gen_random_uuid(), '60000000-0000-0000-0000-000000000001')$$,
  '42501', null, 'staff cannot bill another society');
select throws_ok($$select start_bill_batch(gen_random_uuid(), null, '61000000-0000-0000-0000-000000000001')$$,
  '42501', null, 'staff cannot bill a resident of another society');
select throws_ok($$select start_bill_batch(gen_random_uuid(), null)$$,
  '42501', null, 'staff cannot bill all societies');
select is((select count(*) from bills where customer_id::text like '61000000%'), 0::bigint,
  'staff cannot read other society bills');
select throws_ok($$select retry_failed_bills(current_setting('t.b1')::uuid)$$,
  '42501', null, 'staff cannot retry another society batch');
select tests.reset_role();

-- Worker queue.
select tests.as_user('919999900002');
select throws_ok($$select * from claim_bills(1)$$, '42501', null, 'clients cannot claim bills');
select throws_ok($$select mark_sms_sent(gen_random_uuid())$$, '42501', null, 'clients cannot mark SMS sent');
select throws_ok($$select mark_wa_attempted(gen_random_uuid())$$, '42501', null, 'clients cannot mark WhatsApp attempted');
select tests.reset_role();
select tests.as_service();
select results_eq($$select status, attempts from claim_bills(1)$$, $$values ('sending'::text, 1)$$,
  'first claim takes the oldest queued bill');
select is((select count(*) from claim_bills(1)), 0::bigint, 'second claim finds nothing left to claim');
select set_config('t.sms', (select id from bills where batch_id = current_setting('t.b1')::uuid and status = 'sending')::text, true);
select is(mark_sms_sent(current_setting('t.sms')::uuid), true, 'first SMS mark wins');
select is(mark_sms_sent(current_setting('t.sms')::uuid), false, 'second SMS mark loses');
select is(mark_wa_attempted(current_setting('t.sms')::uuid), true, 'first WhatsApp mark wins');
select is(mark_wa_attempted(current_setting('t.sms')::uuid), false, 'second WhatsApp mark loses');
select tests.reset_role();

-- Retry re-queues failures only.
update bills set status = 'failed', failure_reason = 'x' where id = current_setting('t.sms')::uuid;
select tests.as_user('919999900002');
select is(retry_failed_bills(current_setting('t.b1')::uuid), 1, 'retry re-queues the failed bill');
select tests.reset_role();

-- Single-customer mode bills any positive balance; within 24 h it is skipped.
select tests.as_user('919999900002');
select set_config('t.b2', start_bill_batch('70000000-0000-0000-0000-000000000002', null,
  '61000000-0000-0000-0000-000000000002')::text, true);
select results_eq($$select status, amount from bills where batch_id = current_setting('t.b2')::uuid$$,
  $$values ('queued'::text, 150)$$, 'single customer below threshold is queued');
select tests.reset_role();

-- Both cash and online payments invalidate the previous amount.
insert into payments (customer_id, created_by, amount, mode, payment_date)
values ('61000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000000', 50, 'online', current_date);
select is((select link_status from bills where customer_id = '61000000-0000-0000-0000-000000000004' and batch_id is null),
  'cancel_requested', 'online payment requests link cancellation');
update bills set link_status = 'open' where customer_id = '61000000-0000-0000-0000-000000000004' and batch_id is null;
insert into payments (customer_id, created_by, amount, mode, payment_date)
values ('61000000-0000-0000-0000-000000000004', '00000000-0000-0000-0000-000000000000', 50, 'cash', current_date);
select is((select link_status from bills where customer_id = '61000000-0000-0000-0000-000000000004' and batch_id is null),
  'cancel_requested', 'cash payment requests link cancellation');

-- A bill still sending when cash comes in is flagged for cancellation too.
update bills set status = 'sending' where batch_id = current_setting('t.b2')::uuid;
insert into payments (customer_id, created_by, amount, mode, payment_date)
values ('61000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000000', 10, 'cash', current_date);
select is((select link_status from bills where batch_id = current_setting('t.b2')::uuid),
  'cancel_requested', 'cash during sending requests link cancellation');
update bills set link_status = 'cancelled' where batch_id = current_setting('t.b2')::uuid;
insert into payments (customer_id, created_by, amount, mode, payment_date)
values ('61000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000000', 10, 'cash', current_date);
select is((select link_status from bills where batch_id = current_setting('t.b2')::uuid),
  'cancel_requested', 'cash while re-sending after a cancelled link requests cancellation');

-- Retry skips a failed bill that a newer bill has replaced.
update bills set status = 'failed' where id = current_setting('t.sms')::uuid;
insert into bills (customer_id, amount, status, created_at)
values ('61000000-0000-0000-0000-000000000001', 600, 'sent_whatsapp', now() + interval '1 minute');
select tests.as_user('919999900002');
select is(retry_failed_bills(current_setting('t.b1')::uuid), 0, 'superseded failed bill is not retried');
select tests.reset_role();
select is((select failure_reason from bills where id = current_setting('t.sms')::uuid),
  'Billed again since', 'superseded bill is skipped with a reason');

-- Public bill page: anon reads one bill by token; rows start after the balance was last zero.
insert into customers (id, name, flat_number, society_id, phone) values
  ('61000000-0000-0000-0000-000000000005', 'Paid Off', 'T-5', '60000000-0000-0000-0000-000000000001', '9800000005');
insert into entries (customer_id, created_by, total_amount, entry_date, description) values
  ('61000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000000', 100, current_date - 3, 'old'),
  ('61000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000000', 70, current_date - 1, 'shirts');
insert into payments (customer_id, created_by, amount, mode, payment_date)
values ('61000000-0000-0000-0000-000000000005', '00000000-0000-0000-0000-000000000000', 100, 'online', current_date - 2);
insert into bills (customer_id, amount, status, link_status, link_url, pdf_url, pdf_url_expires_at, token, recipient_phone, bill_snapshot)
values ('61000000-0000-0000-0000-000000000005', 70, 'sent_sms', 'open', 'https://pay.example/l',
        'https://pdf.example/x', now() + interval '1 day', repeat('ab', 24), '919800000005',
        jsonb_build_object('business', 'Santhe Ledger', 'society', 'Bill Test', 'flat', 'T-5', 'name', 'Paid Off',
          'rows', jsonb_build_array(jsonb_build_object('date', current_date - 1, 'note', 'shirts', 'gave', 70, 'got', 0, 'running', 70))));
select tests.as_anon();
select is(get_bill_by_token(repeat('ab', 24))::jsonb - 'rows' - 'business',
  '{"society": "Bill Test", "flat": "T-5", "name": "Paid Off", "amount": 70,
    "pay_url": "https://pay.example/l", "pdf_url": "https://pdf.example/x"}'::jsonb,
  'right token returns the bill with its pay link');
select is(get_bill_by_token(repeat('ab', 24))::jsonb -> 'rows',
  jsonb_build_array(jsonb_build_object('date', current_date - 1, 'note', 'shirts', 'gave', 70, 'got', 0, 'running', 70)),
  'rows start after the balance was last zero');
select ok(get_bill_by_token(repeat('ab', 24))::jsonb ? 'business', 'bill carries the business name');
select is(get_bill_by_token(repeat('cd', 24))::jsonb, null, 'wrong token returns null');
select throws_ok($$select count(*) from bills$$, '42501', null, 'anon cannot read bills');
select tests.reset_role();
update entries set description = 'future private note' where description = 'shirts' and customer_id = '61000000-0000-0000-0000-000000000005';
select is(get_bill_by_token(repeat('ab', 24))::jsonb #>> '{rows,0,note}', 'shirts', 'bills never show future edits');
update customers set phone = '9800000015' where id = '61000000-0000-0000-0000-000000000005';
select is(get_bill_by_token(repeat('ab', 24))::jsonb, null, 'phone reassignment revokes bill access');
update customers set phone = '9800000005' where id = '61000000-0000-0000-0000-000000000005';
update bills set link_status = 'paid' where token = repeat('ab', 24);
select is(get_bill_by_token(repeat('ab', 24))::jsonb, null, 'paid bill no longer returns private data');
update bills set link_status = 'paid', pdf_url_expires_at = now() - interval '1 minute' where token = repeat('ab', 24);
select tests.as_anon();
select is(get_bill_by_token(repeat('ab', 24))::jsonb ->> 'pay_url', null, 'paid bill has no pay link');
select is(get_bill_by_token(repeat('ab', 24))::jsonb ->> 'pdf_url', null, 'expired PDF link is hidden');
select tests.reset_role();

select * from finish();
rollback;
