begin;
select plan(25);

-- Fixtures (as postgres): c1 in society 1, c2 in society 1 (payment only), c3 in society 2.
insert into auth.users (instance_id, id, aud, role) values
  ('00000000-0000-0000-0000-000000000000', 'aaaaaaaa-0000-0000-0000-000000000001', 'authenticated', 'authenticated');
insert into customers (id, name, flat_number, society_id) values
  ('30000000-0000-0000-0000-000000000001', 'Zed One',   'T-1', '10000000-0000-0000-0000-000000000001'),
  ('30000000-0000-0000-0000-000000000002', 'Zed Two',   'T-2', '10000000-0000-0000-0000-000000000001'),
  ('30000000-0000-0000-0000-000000000003', 'Zed Three', 'T-3', '10000000-0000-0000-0000-000000000002'),
  ('30000000-0000-0000-0000-000000000004', 'Zed Empty', 'T-4', '10000000-0000-0000-0000-000000000001');
insert into entries (customer_id, created_by, total_amount, entry_date, is_opening, description) values
  ('30000000-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000001', 500, current_date - 5, false, 'shirts'),
  ('30000000-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000001', 300, current_date - 3, false, null),
  ('30000000-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000001', 999, current_date - 1, true, 'opening'),
  ('30000000-0000-0000-0000-000000000003', 'aaaaaaaa-0000-0000-0000-000000000001', 40,  current_date, false, null);
insert into payments (customer_id, created_by, amount, mode, payment_date) values
  ('30000000-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000001', 200, 'cash', current_date - 2),
  ('30000000-0000-0000-0000-000000000002', 'aaaaaaaa-0000-0000-0000-000000000001', 100, 'cash', current_date - 4);

select tests.as_user('919999900002'); -- admin sees all
select is((select balance from customer_balances where customer_id = '30000000-0000-0000-0000-000000000001'), 1599,
  'balance counts all rows incl. opening (500+300+999-200)');
select is(customer_balance('30000000-0000-0000-0000-000000000001'), 1599, 'customer_balance() matches view');
select is((select balance from customer_balances where customer_id = '30000000-0000-0000-0000-000000000002'), -100,
  'payment-only customer has negative balance');
select is((select last_activity from customer_balances where customer_id = '30000000-0000-0000-0000-000000000001'),
  current_date - 1, 'last_activity = latest of entry/payment dates');
select is((select last_activity from customer_balances where customer_id = '30000000-0000-0000-0000-000000000004'),
  null, 'last_activity null without rows');
select is((select count(*) from ledger_report(current_date - 30, current_date)
  where customer_id = '30000000-0000-0000-0000-000000000001' and kind = 'entry'), 2::bigint,
  'report excludes is_opening entry, includes normal ones');
select is((select count(*) from ledger_report(current_date - 30, current_date)
  where customer_id = '30000000-0000-0000-0000-000000000001' and kind = 'payment'), 1::bigint,
  'report includes payments');
select is((select count(*) from ledger_report(current_date - 30, current_date,
  '10000000-0000-0000-0000-000000000002') where customer_id = '30000000-0000-0000-0000-000000000001'), 0::bigint,
  'report society filter applies');
select tests.reset_role();

select tests.as_user('919999900011'); select is(get_my_role(), 'staff', 'staff A linked');
select is((select count(*) from customer_balances where society_id <> '10000000-0000-0000-0000-000000000001'), 0::bigint,
  'staff A view shows only society 1');
select cmp_ok((select count(*) from customer_balances), '>', 0::bigint, 'staff A view returns society-1 customers');
select is((select count(*) from ledger_report(current_date - 30, current_date)
  where customer_id = '30000000-0000-0000-0000-000000000003'), 0::bigint,
  'staff A report shows only society 1');
select tests.reset_role();

select throws_ok($$insert into payments (customer_id, created_by, amount, mode, payment_date)
  values ('30000000-0000-0000-0000-000000000001', null, 10, 'cash', current_date)$$,
  '23514', null, 'staff-source payment needs created_by');
select throws_ok($$insert into customers (name, flat_number, society_id)
  values ('Dup', ' t-1 ', '10000000-0000-0000-0000-000000000001')$$,
  '23505', null, 'duplicate active flat in society rejected');
select throws_ok($$insert into customers (name, flat_number, society_id, phone)
  values ('BadPhone', 'T-9', '10000000-0000-0000-0000-000000000001', '123')$$,
  null, 'invalid Indian mobile number', 'invalid phone rejected');

select tests.as_user('919999900011');
insert into customers (id, name, flat_number, society_id, phone)
  values ('30000000-0000-0000-0000-000000000009', 'Named', 'T-9', '10000000-0000-0000-0000-000000000001', '98765 43210');
select tests.reset_role();
select is((select created_by_name || '/' || phone from customers where id = '30000000-0000-0000-0000-000000000009'),
  (select name from staff where phone = '919999900011') || '/919876543210',
  'created_by_name from staff, phone normalised');

-- Staff cannot forge provenance (as staff A, society-1 customer).
select tests.as_user('919999900011');
select throws_ok($$insert into payments (customer_id, created_by, amount, source, payment_date)
  values ('30000000-0000-0000-0000-000000000001', auth.uid(), 10, 'gateway', current_date)$$,
  '42501', null, 'staff cannot insert gateway-source payment');
select throws_ok($$insert into payments (customer_id, created_by, amount, is_opening, payment_date)
  values ('30000000-0000-0000-0000-000000000001', auth.uid(), 10, true, current_date)$$,
  '42501', null, 'staff cannot insert opening payment');
select throws_ok($$insert into payments (customer_id, created_by, amount, gateway_payment_id, payment_date)
  values ('30000000-0000-0000-0000-000000000001', auth.uid(), 10, 'x', current_date)$$,
  '42501', null, 'staff cannot set gateway_payment_id');
select lives_ok($$insert into payments (customer_id, created_by, amount, payment_date)
  values ('30000000-0000-0000-0000-000000000001', auth.uid(), 10, current_date)$$,
  'normal staff payment succeeds');
select throws_ok($$insert into entries (customer_id, created_by, total_amount, is_opening, entry_date)
  values ('30000000-0000-0000-0000-000000000001', auth.uid(), 10, true, current_date)$$,
  '42501', null, 'staff cannot insert opening entry');
select throws_ok($$update payments set source = 'opening'
  where customer_id = '30000000-0000-0000-0000-000000000001' and created_by = auth.uid()$$,
  '42501', null, 'staff cannot flip own payment to opening source');
select tests.reset_role();

-- created_by cannot be supplied or rewritten by the client.
create temp table staff_a as select user_id from staff where phone = '919999900011';
grant select on staff_a to authenticated;
select tests.as_user('919999900011');
insert into customers (id, name, flat_number, society_id, created_by)
  values ('30000000-0000-0000-0000-000000000008', 'Forge', 'T-8', '10000000-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000001');
select is((select created_by from customers where id = '30000000-0000-0000-0000-000000000008'),
  (select user_id from staff_a), 'created_by forced to caller on insert');
select tests.reset_role();
update customers set created_by = 'aaaaaaaa-0000-0000-0000-000000000001', created_by_name = 'x'
  where id = '30000000-0000-0000-0000-000000000008';
select is((select created_by from customers where id = '30000000-0000-0000-0000-000000000008'),
  (select user_id from staff_a), 'created_by kept on update');
select is((select created_by_name from customers where id = '30000000-0000-0000-0000-000000000008'),
  (select name from staff where phone = '919999900011'), 'created_by_name kept on update');

select * from finish();
rollback;
