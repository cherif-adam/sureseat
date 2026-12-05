-- SureSeat · migration 0009: demo mode.
--   Version 2 (2026-11-24, after Adam's review of version 1).
--
-- Purpose:
--   1. A demo world kept apart from real users. private.demo_users lists the
--      demo accounts (filled by supabase/queries/21_demo_seed.sql from the
--      demo-…@example.com accounts tool/create_demo_accounts.dart
--      signed up). private.is_demo(user) says whether an account belongs to
--      it. Demo sessions see only demo profiles and rides; real sessions
--      never see them (RESTRICTIVE select policies on users and rides, ANDed
--      with the existing ones, so nothing already allowed is widened).
--   2. Writes can't cross the fence, whatever the path (app or database
--      function): no seat request or acceptance, no thread, no message, no
--      report and no block between a demo account and a real one. Refused
--      like a block (0007): a booking as SS002, the rest as 42501.
--      request_booking() answers a ride of the other world exactly like a
--      ride that doesn't exist (P0002), so it can't even confirm that one
--      exists.
--   3. The shared demo account can't be taken over or broken: its password,
--      email and phone in auth.users can't change (the change is silently
--      kept at the old value), and it can't be deleted (delete_my_account
--      fails with SS009 demo_account). The app hides those rows anyway; this
--      is the server side, because the demo credentials ship in the app.
--   4. private.reset_demo() rebuilds the demo world every night. First
--      private.demo_clear() removes everything that could leave a demo
--      account stuck or changed: rides, bookings, threads, messages (so the
--      rate limits, which count those rows, start from zero), reports made
--      or received, blocks, phone, plate, profile edits, photo link, an app
--      ban (user_account.banned_at) and an Auth ban (auth.users.banned_until),
--      and any MFA factor someone enrolled through the API. Then it creates
--      20 upcoming rides on popular routes over the next 7 days, 9 bookings
--      in every state and 3 conversations. No phone number is ever seeded
--      (Call/WhatsApp must not dial a real person). pg_cron job
--      'sureseat-demo-reset' runs it at 02:00 UTC (03:00 in Tunis).
--      To switch the demo off for good, delete the visitor's row from
--      private.demo_users: it becomes an ordinary account again (bannable,
--      deletable) and the reset leaves it alone.
--   5. public.test_join_demo(): a throwaway test account (rls_check) joins
--      the demo world, so rls_check can prove the fence both ways.
--
-- Every read path, and why it respects the fence (checked against 0000–0008;
-- queries 19 and 20 list the live objects so nothing unlisted hides):
--   • Tables users and rides: the two RESTRICTIVE policies below. Every
--     other select policy on them is ANDed with these.
--   • View rides_public (search, ride details, My trips): security_invoker
--     = true since 0005/0006, so the rides and users policies apply to
--     whoever reads it. It is the only view in public. Search is a query on
--     this view, not an RPC.
--   • bookings, conversations, messages: readable only by the ride's
--     driver and the passenger in them; with the write fence no booking or
--     thread can join the two worlds, so neither side can see the other.
--     Realtime (bookings, conversations, messages) applies the same select
--     policies.
--   • user_account, user_contacts, vehicle_plates, blocks, reports: owner
--     only.
--   • SECURITY DEFINER functions callable over the API (public schema):
--     request_booking: replaced here (point 2). accept_booking,
--     reject_booking, cancel_booking, cancel_ride: act only on the caller's
--     own booking or ride. ride_contacts, ride_driver_plate: need an
--     accepted booking between the two people, which the fence makes
--     impossible across worlds. export_my_data, delete_my_account,
--     test_ban_me, test_delete_my_reports, test_join_demo: the caller's own
--     rows only. Functions in schema private can't be called over the API
--     (the schema isn't exposed).
--   • anon (signed out): no grant on any app table or view since 0006,
--     no select policy for anon anywhere, and no function in
--     public executable by anon (default privileges, 0006). So a signed-out
--     client reads nothing, demo or real; rls_check section 1 and "Demo
--     (0009)" prove it. No extra policy for anon is needed.
--   • Storage 'avatars' (public by URL): demo accounts have no photo (none
--     seeded, the link is cleared nightly), and uploading is closed to them
--     by the two dashboard policies in docs/setup/avatars-storage.md (point
--     4 there, applied by Adam after this migration).
--   • Ratings: none exist (the old driver_rating column isn't in the view).
--
-- Old build (1.0.0+1): nothing changes for it (it never signs in to a demo
-- account).
--
-- Prerequisites:
--   • 0000–0008 applied.
--   • supabase/queries/19_checks_before_0009.sql: every row as expected
--     (rows 3–5: the SQL Editor's role may add a trigger to auth.users and
--     clear an Auth ban and MFA factors; row 6: pg_cron enabled and running).
--
-- Destructive or behaviour-narrowing statements (everything else only adds):
--   • Two RESTRICTIVE select policies (users, rides): rows of demo accounts
--     are hidden from real sessions and the other way round. No account is
--     in private.demo_users yet, so nothing visible today disappears.
--   • CREATE OR REPLACE public.request_booking() (0005): same, except a
--     ride of the other world gets 'ride_not_found' (P0002).
--   • CREATE OR REPLACE private.ride_bookable() (0006): same, plus the
--     same-world rule.
--   • New BEFORE triggers on bookings, conversations, messages, reports and
--     blocks (refuse cross-world writes: none can exist today), on
--     public.users (refuse deleting a seeded demo account) and on
--     auth.users (keep a demo account's password, email and phone).
--   • private.demo_clear() / reset_demo() DELETE and UPDATE, but only rows
--     of accounts listed in private.demo_users (empty until the seed runs).
--   Nothing is deleted or updated by this file itself.
--
-- Error codes the app reads (in addition to SS001–SS008):
--   SS009 demo_account (a seeded demo account can't be deleted)
--
-- One transaction: if any statement fails, nothing changes.
-- Rollback (nothing else depends on these objects; first, if wanted,
-- `select private.demo_clear();` removes what the demo accounts made):
--   select cron.unschedule('sureseat-demo-reset');
--   drop trigger c_refuse_other_world on public.bookings;
--   drop trigger c_refuse_other_world on public.conversations;
--   drop trigger c_refuse_other_world on public.messages;
--   drop trigger c_refuse_other_world on public.reports;
--   drop trigger c_refuse_other_world on public.blocks;
--   drop trigger users_keep_demo on public.users;
--   drop trigger sureseat_keep_demo_login on auth.users;
--   drop policy "users: same world (demo)" on public.users;
--   drop policy "rides: same world (demo)" on public.rides;
--   -- then re-run request_booking from 0005 (section 4) and ride_bookable
--   -- from 0006 (section 6) to restore their previous bodies, and:
--   drop function public.test_join_demo(), private.reset_demo(),
--     private.demo_clear(), private.refuse_other_world(),
--     private.keep_demo_account(), private.keep_demo_login(),
--     private.demo_ride(text, text, text, integer, text, numeric, integer,
--       integer, text, text),
--     private.is_demo(uuid);
--   -- (is_demo last: the avatars policies call it; put them back to their
--   -- 0007 text first, docs/setup/avatars-storage.md)
--   drop table private.demo_users;
-- ─────────────────────────────────────────────────────────────────────────────

begin;

-- ── 1. The demo world ────────────────────────────────────────────────────────
-- role: 'visitor' (the shared account behind "Try the demo"), 'driver',
-- 'passenger' (seeded characters), 'test' (rls_check, test_join_demo).
-- seed_key ('visitor', 'd1'…'d4', 'p1'…'p3') is how reset_demo() finds a
-- character; the profile columns are what reset_demo() puts back.
create table private.demo_users (
  user_id        uuid primary key references public.users (id) on delete cascade,
  role           text not null
    constraint demo_users_role_check check (role in ('visitor', 'driver', 'passenger', 'test')),
  seed_key       text unique
    constraint demo_users_seed_key_check check (seed_key ~ '^(visitor|d[1-4]|p[1-3])$'),
  full_name      text,
  bio            text,
  vehicle_model  text,
  vehicle_colour text,
  constraint demo_users_seed_key_role_check
    check ((role = 'test') = (seed_key is null))
);
revoke all on private.demo_users from public, anon, authenticated;

-- authenticated may call it: the policies below and the avatars Storage
-- policies run as the signed-in user (schema private: USAGE since 0005).
create function private.is_demo(p_uid uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select p_uid is not null
     and exists (select 1 from private.demo_users d where d.user_id = p_uid)
$$;
revoke all on function private.is_demo(uuid) from public, anon;
grant execute on function private.is_demo(uuid) to authenticated;

-- ── 2. Reads: each world sees only itself ────────────────────────────────────
-- (select …) evaluates the caller's side once per statement, not per row.
create policy "users: same world (demo)"
  on public.users as restrictive for select to authenticated
  using (private.is_demo(id) = (select private.is_demo(auth.uid())));
-- A ride whose driver deleted their account (driver_id null) is real.
create policy "rides: same world (demo)"
  on public.rides as restrictive for select to authenticated
  using (private.is_demo(driver_id) = (select private.is_demo(auth.uid())));

-- 0006's rule, plus: only a ride of the caller's own world is bookable
-- (used by the old build's direct insert policy).
create or replace function private.ride_bookable(p_ride_id uuid, p_seats integer)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.rides r
    where r.id = p_ride_id
      and r.driver_id is not null
      and r.driver_id <> auth.uid()
      and r.status = 'scheduled'
      and r.departure_at > now()
      and r.available_seats >= p_seats
      and private.is_demo(r.driver_id) = private.is_demo(auth.uid()))
$$;

-- 0005's function, plus: a ride of the other world is "not found".
create or replace function public.request_booking(p_ride_id uuid, p_seats integer default 1)
returns public.bookings
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_ride public.rides;
  v_booking public.bookings;
begin
  if v_uid is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  if p_seats is null or p_seats not between 1 and 8 then
    raise exception 'invalid_seats' using errcode = 'SS005';
  end if;
  select * into v_ride from public.rides r where r.id = p_ride_id for share;
  if not found or private.is_demo(v_ride.driver_id) <> private.is_demo(v_uid) then
    raise exception 'ride_not_found' using errcode = 'P0002';
  end if;
  if v_ride.driver_id = v_uid then
    raise exception 'own_ride' using errcode = '42501';
  end if;
  if v_ride.status <> 'scheduled' or v_ride.departure_at <= now() then
    raise exception 'ride_not_bookable' using errcode = 'SS002';
  end if;
  if v_ride.available_seats < p_seats then
    raise exception 'ride_full' using errcode = 'SS001';
  end if;
  insert into public.bookings (ride_id, passenger_id, status, seats)
  values (p_ride_id, v_uid, 'pending', p_seats)
  returning * into v_booking;
  return v_booking;
end;
$$;

-- ── 3. Writes: nothing crosses the fence ─────────────────────────────────────
-- Runs as the caller (like 0007's refuse_blocked); the helpers read rows
-- whatever RLS shows. Catches database functions too (request_booking
-- inserts as postgres with the caller's auth.uid()).
create function private.refuse_other_world()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_driver uuid;
  v_passenger uuid;
  v_target uuid;
  v_from uuid;
begin
  case tg_table_name
    when 'bookings' then
      if tg_op = 'UPDATE'
         and not (new.status = 'accepted' and old.status is distinct from 'accepted') then
        return new;
      end if;
      if private.is_demo(private.ride_driver(new.ride_id))
         <> private.is_demo(new.passenger_id) then
        raise exception 'ride_not_bookable' using errcode = 'SS002';
      end if;
    when 'conversations' then
      if private.is_demo(private.ride_driver(new.ride_id))
         <> private.is_demo(new.passenger_id) then
        raise exception 'not_allowed' using errcode = '42501';
      end if;
    when 'messages' then
      -- The sender against the other party of the thread: the passenger
      -- when the driver writes, the driver otherwise.
      select r.driver_id, c.passenger_id into v_driver, v_passenger
      from public.conversations c join public.rides r on r.id = c.ride_id
      where c.id = new.conversation_id;
      if private.is_demo(new.sender_id) <> private.is_demo(
           case when new.sender_id = v_driver then v_passenger else v_driver end) then
        raise exception 'not_allowed' using errcode = '42501';
      end if;
    when 'reports' then
      v_from := coalesce(new.reporter_id, auth.uid());
      foreach v_target in array array[
          new.reported_user_id,
          private.ride_driver(new.ride_id),
          (select m.sender_id from public.messages m where m.id = new.message_id)] loop
        if v_target is not null and private.is_demo(v_from) <> private.is_demo(v_target) then
          raise exception 'not_allowed' using errcode = '42501';
        end if;
      end loop;
    when 'blocks' then
      if private.is_demo(new.blocker_id) <> private.is_demo(new.blocked_id) then
        raise exception 'not_allowed' using errcode = '42501';
      end if;
  end case;
  return new;
end;
$$;

create trigger c_refuse_other_world
  before insert or update of status on public.bookings
  for each row execute function private.refuse_other_world();
create trigger c_refuse_other_world
  before insert on public.conversations
  for each row execute function private.refuse_other_world();
create trigger c_refuse_other_world
  before insert on public.messages
  for each row execute function private.refuse_other_world();
create trigger c_refuse_other_world
  before insert on public.reports
  for each row execute function private.refuse_other_world();
create trigger c_refuse_other_world
  before insert on public.blocks
  for each row execute function private.refuse_other_world();

-- ── 4. The shared demo account stays usable ──────────────────────────────────
-- Auth writes these columns as supabase_auth_admin; security definer reads
-- private.demo_users. Any demo account, test ones included (rls_check
-- proves it with a test account that joined the demo). For every other
-- account the function changes nothing.
create function private.keep_demo_login()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  if exists (select 1 from private.demo_users d where d.user_id = new.id) then
    new.encrypted_password := old.encrypted_password;
    new.email := old.email;
    new.phone := old.phone;
    new.email_change := old.email_change;
    new.phone_change := old.phone_change;
  end if;
  return new;
end;
$$;
revoke all on function private.keep_demo_login() from public, anon, authenticated;

create trigger sureseat_keep_demo_login
  before update of encrypted_password, email, phone, email_change, phone_change
  on auth.users
  for each row execute function private.keep_demo_login();

-- Seeded demo accounts can't be deleted (delete_my_account deletes the auth
-- user; the cascade reaches this row and the whole call rolls back). Test
-- accounts that joined the demo can, so rls_check cleans up after itself.
create function private.keep_demo_account()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  if exists (select 1 from private.demo_users d
             where d.user_id = old.id and d.role <> 'test') then
    raise exception 'demo_account' using errcode = 'SS009';
  end if;
  return old;
end;
$$;
revoke all on function private.keep_demo_account() from public, anon, authenticated;

create trigger users_keep_demo
  before delete on public.users
  for each row execute function private.keep_demo_account();

-- ── 5. Reset ─────────────────────────────────────────────────────────────────
-- Per-user state, 0006–0008 (nothing else stores per-user data):
--   rate limits  counted from rides, bookings, conversations, messages,
--                reports (private.rate_limit); no table of their own
--   bans         user_account.banned_at / ban_reason (set only by Adam or
--                test_ban_me on test accounts; nothing bans automatically,
--                reports included) + the Auth ban of the moderation runbook
--   export, deletion  write no record (export_my_data reads only;
--                delete_my_account deletes the auth user)
--   user_account terms columns: kept (the sign-up's own record)
create function private.demo_clear()
returns void
language plpgsql security definer
set search_path = ''
as $$
begin
  delete from public.reports
  where reporter_id in (select user_id from private.demo_users)
     or reported_user_id in (select user_id from private.demo_users);
  delete from public.blocks
  where blocker_id in (select user_id from private.demo_users)
     or blocked_id in (select user_id from private.demo_users);
  delete from public.rides
  where driver_id in (select user_id from private.demo_users);
  delete from public.bookings
  where passenger_id in (select user_id from private.demo_users);
  delete from public.conversations
  where passenger_id in (select user_id from private.demo_users);
  delete from public.messages
  where sender_id in (select user_id from private.demo_users);
  delete from public.user_contacts
  where user_id in (select user_id from private.demo_users);
  delete from public.vehicle_plates
  where user_id in (select user_id from private.demo_users);
  update public.users u
  set full_name = coalesce(d.full_name, u.full_name),
      bio = d.bio,
      vehicle_model = d.vehicle_model,
      vehicle_colour = d.vehicle_colour,
      avatar_url = null,
      phone_number = null
  from private.demo_users d
  where u.id = d.user_id and d.role <> 'test';
  update public.user_account a
  set banned_at = null, ban_reason = null
  from private.demo_users d
  where a.user_id = d.user_id and d.role <> 'test' and a.banned_at is not null;
  update auth.users au
  set banned_until = null
  from private.demo_users d
  where au.id = d.user_id and d.role <> 'test' and au.banned_until is not null;
  delete from auth.mfa_factors f
  using private.demo_users d
  where f.user_id = d.user_id and d.role <> 'test';
end;
$$;
revoke all on function private.demo_clear() from public, anon, authenticated;

-- One ride for a seeded character: day = days from today (Tunis), at =
-- 'HH:MI' in Tunis. Old text columns as the app sends them; the triggers
-- derive the rest (ride_date, time, price text, driver name, free seats).
create function private.demo_ride(
  p_driver text, p_from text, p_to text, p_day integer, p_at text,
  p_price numeric, p_seats integer, p_minutes integer, p_luggage text,
  p_meeting text)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_driver uuid;
  v_id uuid;
  v_from_fr text;
  v_to_fr text;
begin
  select d.user_id into v_driver from private.demo_users d where d.seed_key = p_driver;
  if v_driver is null then
    return null;
  end if;
  -- French names of the towns the seed uses (as in the app's localities file).
  select t.fr into v_from_fr from (values
      ('tn-tunis-tunis', 'Tunis'), ('tn-sousse-sousse', 'Sousse'),
      ('tn-sfax-sfax', 'Sfax'), ('tn-nabeul-nabeul', 'Nabeul'),
      ('tn-bizerte-bizerte', 'Bizerte'), ('tn-monastir-monastir', 'Monastir'),
      ('tn-medenine-djerba-houmt-souk', 'Djerba - Houmt Souk'),
      ('tn-kairouan-kairouan', 'Kairouan'), ('tn-mahdia-mahdia', 'Mahdia'),
      ('tn-gabes-gabes', 'Gabès'), ('tn-nabeul-hammamet', 'Hammamet'))
    as t(id, fr) where t.id = p_from;
  select t.fr into v_to_fr from (values
      ('tn-tunis-tunis', 'Tunis'), ('tn-sousse-sousse', 'Sousse'),
      ('tn-sfax-sfax', 'Sfax'), ('tn-nabeul-nabeul', 'Nabeul'),
      ('tn-bizerte-bizerte', 'Bizerte'), ('tn-monastir-monastir', 'Monastir'),
      ('tn-medenine-djerba-houmt-souk', 'Djerba - Houmt Souk'),
      ('tn-kairouan-kairouan', 'Kairouan'), ('tn-mahdia-mahdia', 'Mahdia'),
      ('tn-gabes-gabes', 'Gabès'), ('tn-nabeul-hammamet', 'Hammamet'))
    as t(id, fr) where t.id = p_to;
  insert into public.rides (
    driver_id, departure, destination, origin_id, origin_gov,
    destination_id, destination_gov, departure_at, est_duration_min,
    price_tnd, seats_total, available_seats, meeting_point, has_ac, luggage,
    smoking_allowed, pets_allowed, max_two_back, is_daily)
  values (
    v_driver, v_from_fr, v_to_fr, p_from, substring(p_from from '^tn-[a-z]+'),
    p_to, substring(p_to from '^tn-[a-z]+'),
    (((now() at time zone 'Africa/Tunis')::date + p_day) + p_at::time)
      at time zone 'Africa/Tunis',
    p_minutes, p_price, p_seats, p_seats, p_meeting, true, p_luggage,
    false, false, true, false)
  returning id into v_id;
  return v_id;
end;
$$;
revoke all on function private.demo_ride(text, text, text, integer, text,
  numeric, integer, integer, text, text) from public, anon, authenticated;

create function private.reset_demo()
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_visitor uuid;
  v_p1 uuid;
  v_p2 uuid;
  v_p3 uuid;
  r1 uuid; r2 uuid; r7 uuid; r8 uuid; r13 uuid; v1 uuid; v2 uuid;
  c1 uuid; c2 uuid; c3 uuid;
begin
  perform private.demo_clear();

  select user_id into v_visitor from private.demo_users where seed_key = 'visitor';
  select user_id into v_p1 from private.demo_users where seed_key = 'p1';
  select user_id into v_p2 from private.demo_users where seed_key = 'p2';
  select user_id into v_p3 from private.demo_users where seed_key = 'p3';
  if v_visitor is null or v_p1 is null or v_p2 is null or v_p3 is null
     or (select count(*) from private.demo_users where role = 'driver') < 4 then
    return;  -- the seed hasn't registered every character yet
  end if;

  -- 18 rides by the four demo drivers, the next 7 days (Tunis time).
  r1 := private.demo_ride('d1', 'tn-tunis-tunis', 'tn-sousse-sousse', 1, '07:30', 8, 3, 120, 'medium', 'Station Bab Alioua');
  r2 := private.demo_ride('d2', 'tn-tunis-tunis', 'tn-sfax-sfax', 1, '08:00', 15, 3, 210, 'large', 'Place Barcelone');
  perform private.demo_ride('d3', 'tn-sousse-sousse', 'tn-tunis-tunis', 1, '17:30', 8, 2, 120, 'small', 'Gare de Sousse');
  perform private.demo_ride('d4', 'tn-tunis-tunis', 'tn-nabeul-nabeul', 2, '09:00', 4, 3, 75, 'medium', null);
  perform private.demo_ride('d1', 'tn-tunis-tunis', 'tn-bizerte-bizerte', 2, '18:00', 3.5, 3, 70, 'small', 'Bab Saadoun');
  perform private.demo_ride('d2', 'tn-sfax-sfax', 'tn-tunis-tunis', 2, '16:00', 15, 3, 210, 'large', null);
  r7 := private.demo_ride('d3', 'tn-tunis-tunis', 'tn-monastir-monastir', 3, '07:00', 9, 3, 150, 'medium', 'Station Bab Alioua');
  r8 := private.demo_ride('d4', 'tn-tunis-tunis', 'tn-medenine-djerba-houmt-souk', 3, '06:00', 25, 3, 330, 'large', null);
  perform private.demo_ride('d1', 'tn-sousse-sousse', 'tn-tunis-tunis', 3, '18:30', 8, 3, 120, 'medium', null);
  perform private.demo_ride('d2', 'tn-tunis-tunis', 'tn-kairouan-kairouan', 4, '08:30', 7.5, 2, 140, 'small', null);
  perform private.demo_ride('d3', 'tn-tunis-tunis', 'tn-sousse-sousse', 4, '14:00', 8, 4, 120, 'medium', null);
  perform private.demo_ride('d4', 'tn-nabeul-nabeul', 'tn-tunis-tunis', 4, '19:00', 4, 3, 75, 'small', null);
  r13 := private.demo_ride('d1', 'tn-tunis-tunis', 'tn-sfax-sfax', 5, '07:00', 15, 3, 210, 'medium', null);
  perform private.demo_ride('d2', 'tn-tunis-tunis', 'tn-mahdia-mahdia', 5, '09:30', 10, 3, 170, 'medium', null);
  perform private.demo_ride('d3', 'tn-bizerte-bizerte', 'tn-tunis-tunis', 5, '08:00', 3.5, 3, 70, 'small', null);
  perform private.demo_ride('d4', 'tn-tunis-tunis', 'tn-gabes-gabes', 6, '06:30', 20, 3, 300, 'large', null);
  perform private.demo_ride('d1', 'tn-monastir-monastir', 'tn-tunis-tunis', 6, '17:00', 9, 3, 150, 'medium', null);
  perform private.demo_ride('d3', 'tn-tunis-tunis', 'tn-nabeul-hammamet', 7, '10:00', 3.5, 3, 60, 'small', null);

  -- 2 rides by the visitor (My trips as a driver, with requests to answer).
  v1 := private.demo_ride('visitor', 'tn-tunis-tunis', 'tn-sousse-sousse', 2, '08:00', 8, 3, 120, 'medium', 'Station Bab Alioua');
  v2 := private.demo_ride('visitor', 'tn-sousse-sousse', 'tn-tunis-tunis', 6, '18:00', 8, 3, 120, 'medium', null);

  -- Bookings in every state.
  insert into public.bookings (ride_id, passenger_id, status, seats, created_at,
                               cancelled_by, cancel_reason_code, cancelled_at)
  values
    (r1,  v_visitor, 'accepted',  1, now() - interval '20 hours', null, null, null),
    (r1,  v_p1,      'accepted',  1, now() - interval '30 hours', null, null, null),
    (r2,  v_visitor, 'pending',   1, now() - interval '3 hours',  null, null, null),
    (r7,  v_visitor, 'rejected',  1, now() - interval '26 hours', null, null, null),
    (r13, v_visitor, 'cancelled', 1, now() - interval '28 hours', 'passenger',
          'schedule_change', now() - interval '5 hours'),
    (r8,  v_p2,      'pending',   1, now() - interval '2 hours',  null, null, null),
    (v1,  v_p1,      'pending',   1, now() - interval '50 minutes', null, null, null),
    (v1,  v_p2,      'accepted',  1, now() - interval '9 hours',  null, null, null),
    (v2,  v_p3,      'pending',   2, now() - interval '4 hours',  null, null, null);

  update public.rides r
  set available_seats = r.seats_total - coalesce((
        select sum(b.seats) from public.bookings b
        where b.ride_id = r.id and b.status = 'accepted'), 0)::integer
  where r.id in (r1, v1);

  -- 3 conversations.
  insert into public.conversations (ride_id, passenger_id, created_at)
    values (r1, v_visitor, now() - interval '19 hours') returning id into c1;
  insert into public.conversations (ride_id, passenger_id, created_at)
    values (r2, v_visitor, now() - interval '3 hours') returning id into c2;
  insert into public.conversations (ride_id, passenger_id, created_at)
    values (v1, v_p1, now() - interval '45 minutes') returning id into c3;

  insert into public.messages (ride_id, conversation_id, sender_id, content, created_at)
  values
    (r1, c1, v_visitor, 'Bonjour ! Je serai à la station Bab Alioua à 7h20.',
       now() - interval '19 hours'),
    (r1, c1, private.ride_driver(r1), 'Parfait, à demain. Je vous attends devant l''entrée.',
       now() - interval '18 hours'),
    (r2, c2, v_visitor, 'Bonjour, il reste de la place pour une valise moyenne ?',
       now() - interval '3 hours'),
    (r2, c2, private.ride_driver(r2), 'Oui, pas de souci. Je confirme ce soir.',
       now() - interval '2 hours'),
    (v1, c3, v_p1, 'Salam ! Vous passez par Hammam-Lif ? Je peux vous attendre là-bas.',
       now() - interval '40 minutes');
end;
$$;
revoke all on function private.reset_demo() from public, anon, authenticated;

select cron.schedule('sureseat-demo-reset', '0 2 * * *',
                     'select private.reset_demo()');

-- ── 6. Test hook (rls_check) ─────────────────────────────────────────────────
create function public.test_join_demo()
returns void
language plpgsql security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not private.is_test_account() then
    raise exception 'test_accounts_only' using errcode = '42501';
  end if;
  insert into private.demo_users (user_id, role) values (auth.uid(), 'test')
    on conflict (user_id) do nothing;
end;
$$;
revoke all on function public.test_join_demo() from public, anon;
grant execute on function public.test_join_demo() to authenticated;

commit;

-- Read-only summary.
select 'same-world policies' as what, count(*)::text as value
from pg_policies where policyname like '%same world (demo)'
union all
select 'cron job', (select schedule from cron.job where jobname = 'sureseat-demo-reset')
union all
select 'demo accounts registered', (select count(*)::text from private.demo_users);


-- ─────────────────────────────────────────────────────────────────────────────
-- Verification (read-only, after applying): supabase/queries/20_verify_0009.sql
-- Then: the two avatars policies (docs/setup/avatars-storage.md, point 4),
-- supabase/queries/21_demo_seed.sql (Adam). Behaviour: tool/rls_check.dart,
-- section "Demo (0009)".
-- ─────────────────────────────────────────────────────────────────────────────
