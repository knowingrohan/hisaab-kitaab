begin;
select plan(11);

insert into staff (name, phone, is_active) values
  ('Staff A', '919999900041', true), ('Gone', '919999900042', false)
  on conflict (phone) do update set is_active = excluded.is_active;
insert into admins (phone, name) values ('919999900043', 'Adm') on conflict (phone) do nothing;

select tests.as_anon();
select request_login_code('+91 99999 00099', 'sms');
select request_login_code('919999900042', 'sms');
select request_login_code('919999900041', 'telegram');
select request_login_code('garbage', 'sms');
select tests.reset_role();
select is((select count(*)::int from login_code_requests where phone in ('919999900099','919999900042','919999900041')), 0, 'strangers, inactive staff, bad input insert nothing');

select tests.as_anon();
select request_login_code('99999 00041', 'sms');
select tests.reset_role();
select is((select channel from login_code_requests where phone = '919999900041'), 'sms', 'staff request stored normalised');

select tests.as_anon();
select request_login_code('919999900043', 'whatsapp');
select tests.reset_role();
select is((select channel from login_code_requests where phone = '919999900043'), 'whatsapp', 'admin request stored');

select tests.as_anon();
select request_login_code('919999900041', 'sms') from generate_series(1, 6);
select tests.reset_role();
select is((select count(*)::int from login_code_requests where phone = '919999900041'), 5, 'capped at 5 per hour');

select tests.as_anon();
select is((select count(*)::int from login_code_requests), 0, 'anon sees no requests (RLS, no policies)');
select throws_ok($$select login_channel_for('919999900041')$$, '42501', null, 'anon cannot call login_channel_for');
select tests.reset_role();

delete from login_code_requests where phone = '919999900043';
insert into login_code_requests (phone, channel) values ('919999900043', 'sms');
select tests.as_service();
select is(login_channel_for('919999900043'), 'sms', 'first call returns the channel');
select is(login_channel_for('919999900043'), null, 'second call returns null (row consumed)');
select tests.reset_role();
insert into login_code_requests (phone, channel) values ('919999900043', 'whatsapp');
select tests.as_service();
select is(login_channel_for('919999900043'), 'whatsapp', 'a new request row gives a new send');
select tests.reset_role();

delete from login_code_requests;
insert into login_code_requests (phone, channel, created_at) values ('919999900043', 'sms', now() - interval '11 min');
select tests.as_service();
select is(login_channel_for('919999900043'), null, 'null after 10 minutes');
select is(login_channel_for('919999900099'), null, 'null for unknown phone');
select tests.reset_role();

select * from finish();
rollback;
