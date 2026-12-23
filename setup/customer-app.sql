-- Aashreya Finance customer app: one-time setup for a free Supabase project.
-- Paste all of this into Supabase > SQL Editor > New query, and press Run. Running it again is safe.
-- At the end it shows the OFFICE SYNC KEY: copy it into Gold Loan Manager > Settings > Customer app.
--
-- What it keeps: for each customer with a phone number, a copy of their own loan summary
-- (loan number, dates, amounts due, weight), sent by the office app, and their PIN as a bcrypt hash.
-- The office data in OneDrive stays the only real record; this is a read-only copy for customers.
--
-- Safety: the tables are in a private schema that the website key cannot read or change.
-- Customers can only call the portal_* functions below, which check the phone and PIN, lock the
-- number after repeated wrong PINs, and return only that customer's own record.

create extension if not exists pgcrypto with schema extensions;
create schema if not exists portal;
revoke all on schema portal from public, anon, authenticated;

create table if not exists portal.config (id int primary key default 1 check (id = 1), sync_hash text not null);
create table if not exists portal.customers (
  cust_id     text primary key,
  phone       text not null,
  name        text not null default '',
  pin_hash    text,
  pin_v       timestamptz,          -- when the PIN was last set (office) or changed (customer)
  pin_by_cust boolean not null default false,
  must_change boolean not null default true,
  summary     jsonb not null default '{}'::jsonb,
  synced_at   timestamptz not null default now()
);
create index if not exists customers_phone on portal.customers (phone);
create table if not exists portal.sessions (token_hash text primary key, cust_id text not null references portal.customers(cust_id) on delete cascade, expires timestamptz not null);
create table if not exists portal.phone_fail (phone text primary key, fails int not null default 0, locked_until timestamptz);
create table if not exists portal.ip_fail (ip text not null, hour timestamptz not null, fails int not null default 0, primary key (ip, hour));
revoke all on all tables in schema portal from public, anon, authenticated;
alter table portal.config enable row level security; alter table portal.customers enable row level security; alter table portal.sessions enable row level security;
alter table portal.phone_fail enable row level security; alter table portal.ip_fail enable row level security;   -- only the functions below (as owner) use these tables

-- the office sync key: made once, shown once (only its hash is kept)
create temp table if not exists new_sync_key (key text);
do $$ declare k text; begin
  if not exists (select 1 from portal.config) then
    k := encode(extensions.gen_random_bytes(24), 'hex');
    insert into portal.config (id, sync_hash) values (1, encode(extensions.digest(k, 'sha256'), 'hex'));
    delete from new_sync_key; insert into new_sync_key values (k);
  end if;
end $$;

create or replace function portal.norm_phone(p text) returns text language sql immutable as $$ select right(regexp_replace(coalesce(p, ''), '\D', '', 'g'), 10) $$;
create or replace function portal.office_ok(k text) returns boolean language sql stable security definer set search_path = portal, extensions as $$
  select exists (select 1 from portal.config where sync_hash = encode(extensions.digest(coalesce(k, ''), 'sha256'), 'hex')) $$;
create or replace function portal.client_ip() returns text language sql stable as $$
  select coalesce(nullif(split_part(coalesce(current_setting('request.headers', true)::json ->> 'x-forwarded-for', ''), ',', 1), ''), 'unknown') $$;
create or replace function portal.weak_pin(p text) returns boolean language sql immutable as $$
  select p !~ '^[0-9]{6}$' or p ~ '^(.)\1{5}$' or p in ('123456','234567','345678','456789','567890','012345','654321','543210','987654','876543','765432','098765','121212','112233','123123') $$;
create or replace function portal.session_cust(t text) returns text language sql stable security definer set search_path = portal, extensions as $$
  select cust_id from portal.sessions where token_hash = encode(extensions.digest(coalesce(t, ''), 'sha256'), 'hex') and expires > now() $$;
revoke all on all functions in schema portal from public, anon, authenticated;

-- ===== called by the office app (needs the office sync key) =====
create or replace function public.office_ping(k text) returns json language plpgsql security definer set search_path = portal, extensions as $$
begin
  if not portal.office_ok(k) then return json_build_object('ok', false, 'error', 'key'); end if;
  return json_build_object('ok', true, 'customers', (select count(*) from portal.customers), 'with_own_pin', (select count(*) from portal.customers where pin_by_cust));
end $$;

-- rows: [{id, phone, name, summary, pin, pin_v}] ; pin and pin_v only when the office has set a PIN
create or replace function public.office_sync(k text, items json) returns json language plpgsql security definer set search_path = portal, extensions as $$
declare r json; n int := 0; ph text; v timestamptz;
begin
  if not portal.office_ok(k) then return json_build_object('ok', false, 'error', 'key'); end if;
  for r in select * from json_array_elements(items) loop
    ph := portal.norm_phone(r ->> 'phone');
    if length(ph) < 10 or coalesce(r ->> 'id', '') = '' then continue; end if;
    insert into portal.customers as c (cust_id, phone, name, summary, synced_at)
      values (r ->> 'id', ph, coalesce(r ->> 'name', ''), coalesce((r -> 'summary')::jsonb, '{}'::jsonb), now())
      on conflict (cust_id) do update set phone = excluded.phone, name = excluded.name, summary = excluded.summary, synced_at = now();
    v := nullif(r ->> 'pin_v', '')::timestamptz;
    if v is not null and (r ->> 'pin') ~ '^[0-9]{6}$' then
      update portal.customers set pin_hash = extensions.crypt(r ->> 'pin', extensions.gen_salt('bf', 8)), pin_v = v, pin_by_cust = false, must_change = true
        where cust_id = r ->> 'id' and (pin_v is null or v > pin_v);
      if found then delete from portal.sessions where cust_id = r ->> 'id'; delete from portal.phone_fail where phone_fail.phone = ph; end if;
    end if;
    n := n + 1;
  end loop;
  return json_build_object('ok', true, 'saved', n,
    'own_pin', (select coalesce(json_agg(cust_id), '[]'::json) from portal.customers where pin_by_cust));
end $$;

-- ids: every customer id that should stay; anyone else is removed from the customer app
create or replace function public.office_prune(k text, ids json) returns json language plpgsql security definer set search_path = portal, extensions as $$
declare n int;
begin
  if not portal.office_ok(k) then return json_build_object('ok', false, 'error', 'key'); end if;
  if json_array_length(ids) = 0 then return json_build_object('ok', true, 'removed', 0); end if;
  delete from portal.customers where cust_id not in (select json_array_elements_text(ids));
  get diagnostics n = row_count;
  return json_build_object('ok', true, 'removed', n);
end $$;

-- ===== called by the customer app =====
create or replace function public.portal_login(phone text, pin text) returns json language plpgsql security definer set search_path = portal, extensions as $$
declare ph text := portal.norm_phone(phone); v_ip text := portal.client_ip(); f portal.phone_fail; c portal.customers; hit portal.customers; t text; v_h timestamptz := date_trunc('hour', now()); ipn int;
begin
  select fails into ipn from portal.ip_fail where ip_fail.ip = v_ip and ip_fail.hour = v_h;
  if coalesce(ipn, 0) >= 30 then return json_build_object('ok', false, 'error', 'busy', 'wait', extract(epoch from (v_h + interval '1 hour' - now()))::int); end if;
  select * into f from portal.phone_fail where phone_fail.phone = ph;
  if f.locked_until is not null and f.locked_until > now() then
    return json_build_object('ok', false, 'error', 'locked', 'wait', extract(epoch from (f.locked_until - now()))::int);
  end if;
  for c in select * from portal.customers where customers.phone = ph and pin_hash is not null loop
    if hit.cust_id is null and c.pin_hash = extensions.crypt(coalesce(pin, ''), c.pin_hash) then hit := c; end if;
  end loop;
  if hit.cust_id is null then
    perform extensions.crypt('000000', extensions.gen_salt('bf', 8));   -- same work whether or not the number exists
    insert into portal.ip_fail as x (ip, hour, fails) values (v_ip, v_h, 1) on conflict on constraint ip_fail_pkey do update set fails = x.fails + 1;
    insert into portal.phone_fail as x (phone, fails) values (ph, 1) on conflict on constraint phone_fail_pkey do update set fails = x.fails + 1;
    select * into f from portal.phone_fail where phone_fail.phone = ph;
    if f.fails >= 5 then
      update portal.phone_fail set locked_until = now() + least(interval '24 hours', interval '15 minutes' * power(2, f.fails - 5)) where phone_fail.phone = ph;
      return json_build_object('ok', false, 'error', 'locked', 'wait', extract(epoch from least(interval '24 hours', interval '15 minutes' * power(2, f.fails - 5)))::int);
    end if;
    return json_build_object('ok', false, 'error', 'wrong', 'left', 5 - f.fails);
  end if;
  delete from portal.phone_fail where phone_fail.phone = ph;
  delete from portal.sessions where expires < now();
  t := encode(extensions.gen_random_bytes(32), 'hex');
  insert into portal.sessions (token_hash, cust_id, expires) values (encode(extensions.digest(t, 'sha256'), 'hex'), hit.cust_id, now() + interval '90 days');
  return json_build_object('ok', true, 'token', t, 'must_change', hit.must_change, 'name', hit.name);
end $$;

create or replace function public.portal_me(token text) returns json language plpgsql security definer set search_path = portal, extensions as $$
declare id text := portal.session_cust(token); c portal.customers;
begin
  if id is null then return json_build_object('ok', false, 'error', 'session'); end if;
  select * into c from portal.customers where cust_id = id;
  if c.must_change then return json_build_object('ok', true, 'must_change', true, 'name', c.name); end if;
  return json_build_object('ok', true, 'must_change', false, 'name', c.name, 'summary', c.summary, 'synced_at', c.synced_at);
end $$;

create or replace function public.portal_change_pin(token text, old_pin text, new_pin text) returns json language plpgsql security definer set search_path = portal, extensions as $$
declare id text := portal.session_cust(token); c portal.customers;
begin
  if id is null then return json_build_object('ok', false, 'error', 'session'); end if;
  select * into c from portal.customers where cust_id = id;
  if c.pin_hash <> extensions.crypt(coalesce(old_pin, ''), c.pin_hash) then return json_build_object('ok', false, 'error', 'old'); end if;
  if portal.weak_pin(coalesce(new_pin, '')) then return json_build_object('ok', false, 'error', 'weak'); end if;
  if c.pin_hash = extensions.crypt(new_pin, c.pin_hash) then return json_build_object('ok', false, 'error', 'same'); end if;
  update portal.customers set pin_hash = extensions.crypt(new_pin, extensions.gen_salt('bf', 8)), pin_v = now(), pin_by_cust = true, must_change = false where cust_id = id;
  delete from portal.sessions where cust_id = id and token_hash <> encode(extensions.digest(token, 'sha256'), 'hex');
  return json_build_object('ok', true);
end $$;

create or replace function public.portal_logout(token text) returns json language sql security definer set search_path = portal, extensions as $$
  delete from portal.sessions where token_hash = encode(extensions.digest(coalesce(token, ''), 'sha256'), 'hex'); select json_build_object('ok', true) $$;

-- ===== UPI payments that customers report (added later; running this whole file again adds them) =====
-- A customer pays by UPI in their own app, then enters the 12-digit UTR here. Nothing moves money: office staff
-- check their bank and record the payment in the office app, which marks the report approved (or rejected).
create table if not exists portal.payments (
  id uuid primary key default gen_random_uuid(), cust_id text not null, loan_no text not null, amount numeric(12,2) not null,
  utr text not null unique, status text not null default 'pending' check (status in ('pending','approved','rejected')),
  created_at timestamptz not null default now(), decided_at timestamptz, note text not null default '');
create index if not exists payments_status on portal.payments (status, created_at);
alter table portal.payments enable row level security;
revoke all on portal.payments from public, anon, authenticated;

create or replace function public.portal_pay_submit(token text, loan text, amt numeric, ref text) returns json language plpgsql security definer set search_path = portal, extensions as $$
declare v_id text := portal.session_cust(token); c portal.customers; l jsonb; n int;
begin
  if v_id is null then return json_build_object('ok', false, 'error', 'session'); end if;
  ref := regexp_replace(coalesce(ref, ''), '\s', '', 'g');
  if ref !~ '^[0-9]{12}$' then return json_build_object('ok', false, 'error', 'utr'); end if;
  select * into c from portal.customers where cust_id = v_id;
  if c.must_change then return json_build_object('ok', false, 'error', 'session'); end if;
  select x into l from jsonb_array_elements(coalesce(c.summary -> 'loans', '[]'::jsonb)) x where x ->> 'no' = loan and x ->> 'status' <> 'closed' limit 1;
  if l is null then return json_build_object('ok', false, 'error', 'loan'); end if;
  if amt is null or amt <= 0 or amt > coalesce((l ->> 'total')::numeric, 0) + 1 then return json_build_object('ok', false, 'error', 'amount'); end if;
  select count(*) into n from portal.payments p where p.cust_id = v_id and p.status = 'pending';
  if n >= 10 then return json_build_object('ok', false, 'error', 'many'); end if;
  begin
    insert into portal.payments (cust_id, loan_no, amount, utr) values (v_id, loan, round(amt, 2), ref);
  exception when unique_violation then return json_build_object('ok', false, 'error', 'dup'); end;
  return json_build_object('ok', true);
end $$;

create or replace function public.portal_pay_list(token text) returns json language plpgsql security definer set search_path = portal, extensions as $$
declare v_id text := portal.session_cust(token);
begin
  if v_id is null then return json_build_object('ok', false, 'error', 'session'); end if;
  return json_build_object('ok', true, 'payments', (select coalesce(json_agg(json_build_object('loan', p.loan_no, 'amount', p.amount, 'utr', p.utr, 'status', p.status, 'at', p.created_at, 'note', p.note) order by p.created_at desc), '[]'::json)
    from (select * from portal.payments where cust_id = v_id order by created_at desc limit 30) p));
end $$;

create or replace function public.office_pay_list(k text) returns json language plpgsql security definer set search_path = portal, extensions as $$
begin
  if not portal.office_ok(k) then return json_build_object('ok', false, 'error', 'key'); end if;
  return json_build_object('ok', true, 'payments', (select coalesce(json_agg(json_build_object('id', p.id, 'cust_id', p.cust_id, 'name', c.name, 'phone', c.phone, 'loan', p.loan_no, 'amount', p.amount, 'utr', p.utr, 'at', p.created_at) order by p.created_at), '[]'::json)
    from portal.payments p left join portal.customers c on c.cust_id = p.cust_id where p.status = 'pending'));
end $$;

create or replace function public.office_pay_decide(k text, pay uuid, decision text, why text) returns json language plpgsql security definer set search_path = portal, extensions as $$
begin
  if not portal.office_ok(k) then return json_build_object('ok', false, 'error', 'key'); end if;
  if decision not in ('approved', 'rejected') then return json_build_object('ok', false, 'error', 'decision'); end if;
  update portal.payments set status = decision, decided_at = now(), note = left(coalesce(why, ''), 200) where id = pay and status = 'pending';
  if not found then return json_build_object('ok', false, 'error', 'gone'); end if;
  return json_build_object('ok', true);
end $$;

revoke all on function public.portal_pay_submit(text, text, numeric, text), public.portal_pay_list(text), public.office_pay_list(text), public.office_pay_decide(text, uuid, text, text) from public;
grant execute on function public.portal_pay_submit(text, text, numeric, text), public.portal_pay_list(text), public.office_pay_list(text), public.office_pay_decide(text, uuid, text, text) to anon, authenticated;

revoke all on function public.office_ping(text), public.office_sync(text, json), public.office_prune(text, json),
  public.portal_login(text, text), public.portal_me(text), public.portal_change_pin(text, text, text), public.portal_logout(text) from public;
grant execute on function public.office_ping(text), public.office_sync(text, json), public.office_prune(text, json),
  public.portal_login(text, text), public.portal_me(text), public.portal_change_pin(text, text, text), public.portal_logout(text) to anon, authenticated;

-- shows the office sync key the first time this runs; later runs show nothing here (the key is not kept)
select coalesce((select key from new_sync_key limit 1), '(already set up: use the key you saved the first time)') as office_sync_key;
