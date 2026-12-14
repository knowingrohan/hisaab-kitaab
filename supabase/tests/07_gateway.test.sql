begin;
select plan(21);

-- One resident owing 600 with a sent bill (open link), and one with a cancelled bill after cash.
insert into societies (id, name, sort_order) values ('80000000-0000-0000-0000-000000000001', 'Gateway Test', 98);
insert into customers (id, name, flat_number, society_id, phone) values
  ('81000000-0000-0000-0000-000000000001', 'Online Payer', 'G-1', '80000000-0000-0000-0000-000000000001', '9800000101'),
  ('81000000-0000-0000-0000-000000000002', 'Paid Twice',   'G-2', '80000000-0000-0000-0000-000000000001', '9800000102');
insert into entries (customer_id, created_by, total_amount, entry_date) values
  ('81000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000000', 600, current_date),
  ('81000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000000', 500, current_date);
insert into bills (customer_id, amount, status, link_status, reference) values
  ('81000000-0000-0000-0000-000000000001', 600, 'sent_whatsapp', 'open', 'HKGW00000001'),
  ('81000000-0000-0000-0000-000000000002', 500, 'sent_whatsapp', 'open', 'HKGW00000002');

-- Clients cannot record gateway payments.
select tests.as_user('919999900002');
select throws_ok($$select record_gateway_payment('HKGW00000001', 'zp_x', 600, current_date)$$,
  '42501', null, 'clients cannot record gateway payments');
select tests.reset_role();

select tests.as_service();
select is(record_gateway_payment('HKGW00000001', 'zp_1', 600, '2026-12-10'), 'recorded', 'first delivery records');
select is(record_gateway_payment('HKGW00000001', 'zp_1', 600, '2026-12-10'), 'duplicate', 'second delivery is a duplicate');
select tests.reset_role();
select is((select count(*) from payments where gateway_payment_id = 'zp_1'), 1::bigint, 'exactly one payment row');
select results_eq(
  $$select customer_id, amount, mode, source, created_by, payment_date from payments where gateway_payment_id = 'zp_1'$$,
  $$values ('81000000-0000-0000-0000-000000000001'::uuid, 600, 'online'::text, 'gateway'::text, null::uuid, '2026-12-10'::date)$$,
  'gateway payment row: online, source gateway, no created_by, paid-on date');
select is((select link_status from bills where reference = 'HKGW00000001'), 'paid', 'bill link marked paid');
select is(customer_balance('81000000-0000-0000-0000-000000000001'), 0, 'balance settled');

-- Cash taken, link cancelled, then the resident pays the old link anyway: still recorded, balance negative.
insert into payments (customer_id, created_by, amount, mode) values
  ('81000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000000', 500, 'cash');
update bills set link_status = 'cancelled' where reference = 'HKGW00000002';
select tests.as_service();
select is(record_gateway_payment('HKGW00000002', 'zp_2', 500, current_date), 'recorded', 'payment on a cancelled link records');
select tests.reset_role();
select is(customer_balance('81000000-0000-0000-0000-000000000002'), -500, 'balance goes negative (advance)');

-- A link the worker gave up cancelling can still be paid.
update bills set link_status = 'cancel_failed', status = 'sent_sms' where reference = 'HKGW00000002';
select tests.as_service();
select is(record_gateway_payment('HKGW00000002', 'zp_3', 1, current_date), 'recorded', 'payment on a cancel_failed link records');
select is((select link_status from bills where reference = 'HKGW00000002'), 'paid', 'cancel_failed -> paid');

-- 'paid' is final: a late worker cancel result does not overwrite it.
update bills set link_status = 'cancel_failed' where reference = 'HKGW00000002';
select is((select link_status from bills where reference = 'HKGW00000002'), 'paid', 'paid link_status is not overwritten');

select is(record_gateway_payment('HKNOSUCHBILL', 'zp_4', 100, current_date), 'unknown_reference', 'unknown reference');
select tests.reset_role();

select tests.as_user('919999900002');
select throws_ok($$insert into payments (customer_id, amount, mode, source, gateway_payment_id)
  values ('81000000-0000-0000-0000-000000000001', 100, 'online', 'gateway', 'fake')$$,
  '42501', null, 'admin cannot fabricate gateway payments');
select throws_ok($$update payments set created_by = auth.uid() where source = 'staff'$$,
  '42501', null, 'admin cannot change payment authorship');
select throws_ok($$update payments set customer_id = gen_random_uuid() where source = 'staff'$$,
  '42501', null, 'payments cannot move between residents');
update payments set amount = 1 where gateway_payment_id = 'zp_1';
delete from payments where gateway_payment_id = 'zp_1';
select throws_ok($$select * from gateway_exceptions$$, '42501', null, 'exceptions require service access');
select tests.reset_role();
select is((select amount from payments where gateway_payment_id = 'zp_1'), 600, 'gateway rows survive admin edits and deletes');
select tests.as_service();
insert into gateway_exceptions (gateway_payment_id, reference, amount_text, reason)
  select 'zp_4','HKNOSUCHBILL','100','unknown_reference' from generate_series(1,2)
  on conflict (gateway_payment_id) do nothing;
select is((select count(*) from gateway_exceptions where gateway_payment_id = 'zp_4'), 1::bigint, 'exception retries deduplicate');
update bills set wa_message_id = 'test.failed', wa_attempted_at = now() where reference = 'HKGW00000001';
update bills set status = 'failed' where reference = 'HKGW00000001';
select ok((select wa_message_id is null and wa_attempted_at is null from bills where reference = 'HKGW00000001'),
  'confirmed failed delivery releases WhatsApp guard');
update bills set status = 'sending', wa_attempted_at = now() where reference = 'HKGW00000001';
update bills set status = 'failed' where reference = 'HKGW00000001';
select ok((select wa_attempted_at is not null from bills where reference = 'HKGW00000001'),
  'unknown delivery preserves WhatsApp guard');
select tests.reset_role();

select * from finish();
rollback;
