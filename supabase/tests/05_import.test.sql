begin;
select plan(11);

select tests.as_user('919999900002'); -- admin
select results_eq(
  $$select added, skipped from import_residents('[
    {"society_id":"10000000-0000-0000-0000-000000000001","flat":"IMP-1","name":"Imp One","phone":"98765 43210","balance":500},
    {"society_id":"10000000-0000-0000-0000-000000000001","flat":"IMP-2","name":"","balance":-200}
  ]'::jsonb)$$,
  $$values (2, 0)$$, 'first import adds both rows');
select is((select balance from customer_balances where flat_number = 'IMP-1'), 500, 'positive opening balance');
select is((select balance from customer_balances where flat_number = 'IMP-2'), -200, 'negative opening balance');
select is((select name from customers where flat_number = 'IMP-2'), 'IMP-2', 'empty name defaults to flat');
select is((select phone from customers where flat_number = 'IMP-1'), '919876543210', 'phone normalised');
select is((select count(*) from ledger_report(current_date - 1, current_date + 1)
  where name in ('Imp One', 'IMP-2')), 0::bigint, 'report excludes opening rows');

select results_eq(
  $$select added, skipped from import_residents('[
    {"society_id":"10000000-0000-0000-0000-000000000001","flat":" imp-1 ","name":"Again","balance":500},
    {"society_id":"10000000-0000-0000-0000-000000000001","flat":"IMP-2","name":"Again","balance":-200}
  ]'::jsonb)$$,
  $$values (0, 2)$$, 'second import skips existing flats');
select is((select count(*) from entries e join customers c on c.id = e.customer_id
  where c.flat_number = 'IMP-1' and e.is_opening), 1::bigint, 'opening entry not duplicated');
select is((select count(*) from payments p join customers c on c.id = p.customer_id
  where c.flat_number = 'IMP-2' and p.is_opening and p.source = 'opening'), 1::bigint,
  'opening payment not duplicated');
select tests.reset_role();

select tests.as_user('919999900011'); -- staff
select throws_ok(
  $$select * from import_residents('[]'::jsonb)$$,
  '42501', null, 'staff cannot import');
select tests.reset_role();

select tests.as_anon();
select throws_ok(
  $$select * from import_residents('[]'::jsonb)$$,
  '42501', null, 'anon cannot import');
select tests.reset_role();

select * from finish();
rollback;
