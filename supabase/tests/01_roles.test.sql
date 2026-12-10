begin;
select plan(17);

select is(normalize_phone('+91 98765 43210'), '919876543210', 'normalises +91 with spaces');
select is(normalize_phone('09876543210'), '919876543210', 'normalises leading 0');
select is(normalize_phone('9876543210'), '919876543210', 'normalises 10 digits');
select is(normalize_phone('919876543210'), '919876543210', 'keeps 12 digits');
select is(normalize_phone('12345'), null, 'rejects short');
select is(normalize_phone('+1 4155550100'), null, 'rejects non-Indian');

insert into admins (phone, name, is_developer) values
  ('919999900001', 'Dev', true), ('919999900002', 'Admin', false)
  on conflict (phone) do nothing;
insert into staff (name, phone, is_active) values
  ('Active', '919999900011', true), ('Gone', '919999900012', false)
  on conflict (phone) do update set is_active = excluded.is_active;

select tests.as_user('919999900001');
select is(get_my_role(), 'developer', 'developer role');
select tests.reset_role();

select tests.as_user('919999900002');
select is(get_my_role(), 'admin', 'admin role');
select lives_ok($$insert into admins (phone, name) values ('919999900099', 'Plain')$$,
  'admin can add a plain admin');
select throws_ok($$insert into admins (phone, name, is_developer) values ('919999900098', 'Dev2', true)$$,
  '42501', null, 'admin cannot add a developer');
select tests.reset_role();

select tests.as_user('919999900011');
select is(get_my_role(), 'staff', 'active staff role');
select tests.reset_role();
select isnt((select user_id from staff where phone = '919999900011'), null, 'staff user_id linked');

select tests.as_user('919999900012');
select is(get_my_role(), 'unknown', 'inactive staff is unknown');
select tests.reset_role();

select tests.as_user('919999900003');
select is(get_my_role(), 'unknown', 'stranger is unknown');
select throws_ok($$insert into app_config (id, owner_name) values (1, 'x')$$,
  null, null, 'stranger cannot insert app_config');
select tests.reset_role();

insert into staff (name, phone) values ('T', '98765 43210');
select is((select phone from staff where name = 'T'), '919876543210', 'staff phone normalised by trigger');
select throws_ok($$insert into staff (name, phone) values ('T2', '9876543210')$$,
  '23505', null, 'duplicate staff phone rejected');

select * from finish();
rollback;
