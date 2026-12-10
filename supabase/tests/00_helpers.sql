-- Test helpers, applied once by run.sh (outside any test transaction).
create extension if not exists pgtap;
drop schema if exists tests cascade;
create schema tests;
grant usage on schema tests to authenticated, anon, service_role;

-- Acts as the user with this phone (created in auth.users if missing).
create or replace function tests.as_user(p_phone text) returns void
language plpgsql as $$
declare v_id uuid;
begin
  set local role postgres; -- may switch identity from any current role
  select id into v_id from auth.users where phone = p_phone;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, phone, phone_confirmed_at,
      created_at, updated_at, raw_app_meta_data, raw_user_meta_data)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated',
      p_phone, now(), now(), now(), '{}', '{}');
  end if;
  perform set_config('request.jwt.claims',
    json_build_object('sub', v_id, 'role', 'authenticated', 'phone', p_phone)::text, true);
  set local role authenticated;
end $$;

create or replace function tests.as_anon() returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  set local role anon;
end $$;

create or replace function tests.as_service() returns void
language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  set local role service_role;
end $$;

create or replace function tests.reset_role() returns void
language plpgsql as $$
begin
  set local role postgres;
  perform set_config('request.jwt.claims', '', true);
end $$;

-- Lets `supabase test db` (pg_prove) treat this file as a passing test file.
select plan(1);
select pass('test helpers loaded');
select * from finish();
