begin;
select plan(15);

-- Link staff users (get_my_role sets staff.user_id) and create a society-2 entry/payment.
select tests.as_user('919999900011'); select is(get_my_role(), 'staff', 'staff A linked'); select tests.reset_role();
select tests.as_user('919999900012'); select is(get_my_role(), 'staff', 'staff B linked'); select tests.reset_role();

select tests.as_user('919999900011');
select is((select count(*) from customers), 3::bigint, 'staff A sees only society-1 customers');
select is((select count(*) from entries where customer_id = '20000000-0000-0000-0000-000000000004'), 0::bigint,
  'staff A sees no society-2 entries');
select is((select count(*) from payments where customer_id = '20000000-0000-0000-0000-000000000004'), 0::bigint,
  'staff A sees no society-2 payments');
select cmp_ok((select count(*) from entries), '>', 0::bigint, 'staff A sees society-1 entries');
select throws_ok($$insert into entries (customer_id, created_by, total_amount, entry_date)
  values ('20000000-0000-0000-0000-000000000004', auth.uid(), 10, current_date)$$,
  '42501', null, 'staff A cannot insert entry for society-2 customer');
select lives_ok($$insert into entries (customer_id, created_by, total_amount, entry_date)
  values ('20000000-0000-0000-0000-000000000001', auth.uid(), 10, current_date)$$,
  'staff A can insert entry for society-1 customer');
select throws_ok($$insert into payments (customer_id, created_by, amount, mode, payment_date)
  values ('20000000-0000-0000-0000-000000000004', auth.uid(), 10, 'cash', current_date)$$,
  '42501', null, 'staff A cannot insert payment for society-2 customer');
select throws_ok($$insert into customers (name, flat_number, society_id)
  values ('X', '1', '10000000-0000-0000-0000-000000000002')$$,
  '42501', null, 'staff A cannot insert customer into society 2');
select lives_ok($$update customers set name = name where id = '20000000-0000-0000-0000-000000000004'$$,
  'update of society-2 customer is not an error');
select tests.reset_role();
select is((select name from customers where id = '20000000-0000-0000-0000-000000000004'), 'Sunita Reddy',
  'society-2 customer unchanged');

-- A staff with edit_customers must not move a customer to another society.
update staff set permissions = permissions || '{"edit_customers": true}' where phone = '919999900011';
select tests.as_user('919999900011');
select throws_ok($$update customers set society_id = '10000000-0000-0000-0000-000000000002'
  where id = '20000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'staff A cannot move customer to society 2');
select tests.reset_role();

select tests.as_user('919999900012');
select is((select count(*) from customers) + (select count(*) from entries) + (select count(*) from payments),
  0::bigint, 'staff B (no society) sees nothing');
select tests.reset_role();

create temp table total as select count(*) n from customers;
grant select on total to authenticated;
select tests.as_user('919999900002');
select is((select count(*) from customers), (select n from total), 'admin sees all customers');
select tests.reset_role();

select * from finish();
rollback;
