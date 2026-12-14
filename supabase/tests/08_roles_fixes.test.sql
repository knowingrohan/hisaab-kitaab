begin;
select plan(29);

-- Previously linked residents and legacy email co-owners have no MVP role.
select tests.as_user('919999900081');
select set_config('t.legacy', auth.uid()::text, true);
select tests.reset_role();
insert into co_owners (email, is_developer) values ('retired@example.test', true);
update auth.users set email = 'retired@example.test' where id = current_setting('t.legacy')::uuid;
update customers set user_id = current_setting('t.legacy')::uuid
where id = '20000000-0000-0000-0000-000000000001';
select tests.as_user('919999900081');
select is(get_my_role(), 'unknown', 'legacy account has no role');
select is(is_owner(), false, 'legacy co-owner email cannot grant admin');
select is(is_super_admin(), false, 'legacy email cannot grant developer');
select is((select count(*) from customers), 0::bigint, 'legacy customer links grant no reads');
select is((select count(*) from entries), 0::bigint, 'legacy customer links grant no ledger reads');
select is((select count(*) from app_config), 0::bigint, 'stranger cannot read config');
select is((select count(*) from societies), 0::bigint, 'stranger cannot read societies');
select throws_ok($$select * from import_residents('[]')$$, '42501', null, 'retired role cannot import');
select tests.reset_role();

-- Settings can be upserted by a phone admin, without reviving first-owner claims.
select tests.as_user('919999900002');
select lives_ok($$insert into app_config (id, threshold_amount) values (1, 241)
  on conflict (id) do update set threshold_amount = excluded.threshold_amount$$,
  'phone admin can upsert settings');
select is((select threshold_amount from app_config), 241, 'threshold updated');
select throws_ok($$update app_config set owner_uid = auth.uid()$$,
  '42501', null, 'admin cannot grant a permanent owner UID');
select tests.reset_role();
delete from app_config;
select tests.as_user('919999900002');
select lives_ok($$insert into app_config (id, business_name) values (1, 'Ledger')$$,
  'phone admin can create first config row');
select tests.reset_role();
update auth.users set phone_confirmed_at = null where phone = '919999900002';
select tests.as_user('919999900002');
select is(get_my_role(), 'unknown', 'unconfirmed phone cannot sign in as admin');
select is(is_owner(), false, 'unconfirmed phone cannot access owner policies');
select tests.reset_role();

-- Entry audit is server-authored and rolls back with the actual change.
select tests.as_user('919999900011');
select is(get_my_role(), 'staff', 'staff account linked');
select is((select count(*) from societies), 1::bigint, 'staff only see assigned society');
insert into entries (id, customer_id, created_by, total_amount)
values ('88000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', auth.uid(), 15);
update entries set total_amount = 22, description = 'edit'
where id = '88000000-0000-0000-0000-000000000001';
update entries set total_amount = 22 where id = '88000000-0000-0000-0000-000000000001';
select throws_ok($$update entries set total_amount = -5
  where id = '88000000-0000-0000-0000-000000000001'$$, '23514', null, 'invalid change rolls back');
select is((select edit_count from entries where id = '88000000-0000-0000-0000-000000000001'),
  1, 'failed and unchanged saves do not increment edit count');
select results_eq(
  $$select amount_before, amount_after, description_after, edited_by, edited_by_name
    from entry_edits where entry_id = '88000000-0000-0000-0000-000000000001'$$,
  $$select 15, 22, 'edit'::text, auth.uid(), name from staff where id = my_staff_id()$$,
  'audit captures exactly one change with verified editor');
select throws_ok($$update entries set edit_count = 0$$,
  '42501', null, 'client cannot rewrite edit count');
select throws_ok($$insert into entry_edits default values$$,
  '42501', null, 'client cannot insert a fake audit row');
select tests.reset_role();

select tests.as_anon();
select lives_ok($$select request_login_code('919999900011', null)$$,
  'null channel is ignored even for registered numbers');
select request_login_code('919999900011', 'whatsapp');
select tests.reset_role();
update staff set phone = '919999900083' where phone = '919999900011';
select tests.as_service();
select is(login_channel_for('919999900011'), null, 'stale OTP request no longer eligible');
select tests.reset_role();
select tests.as_user('919999900011');
select is(is_active_staff(), false, 'old linked account lost access immediately');
select is(my_staff_society(), null, 'old account has no society');
select is(has_staff_permission('view_entries'), false, 'old account lost permissions');
select is((select count(*) from staff), 0::bigint, 'old account cannot read replacement phone');
select is((select count(*) from customers), 0::bigint, 'old account cannot read residents');
select tests.reset_role();
select tests.as_user('919999900083');
select is(get_my_role(), 'staff', 'new confirmed phone can link the staff row');
select tests.reset_role();

select * from finish();
rollback;
