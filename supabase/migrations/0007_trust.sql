-- SureSeat · migration 0007: trust.
--
-- Purpose:
--   1. Account record: public.user_account, one row per
--      user, readable by its owner only: the terms version accepted at
--      sign-up and when, when the 18+ box was ticked, and banned_at (set by
--      Adam, never by the app). handle_new_user() fills it from the sign-up
--      metadata the app sends (terms_version, adult_confirmed);
--      existing accounts get a row with nulls (they signed up before the
--      terms existed).
--   2. Bans: a banned user (user_account.banned_at set) can't publish, edit
--      a ride or their profile, request a seat, accept a passenger, start a
--      thread, send a message, report, upload a photo or save a phone or
--      plate. They can still read, cancel, export their data and delete
--      their account. Error SS008. The moderation runbook also bans
--      the Auth user, so the person can't sign in again; this covers the
--      hour a token stays valid and any session already open.
--   3. Blocks: public.blocks (blocker → blocked). Between two people who
--      blocked each other (either way): no seat request, no acceptance, no
--      new thread, no message, no phone or plate. The blocked person isn't
--      told: a booking is refused like any unbookable ride (SS002), a
--      thread or message like any refused write (42501).
--   4. Reports: public.reports (a user, a ride and/or a message; reason
--      code, optional details). The reporter can read their own reports;
--      only the operator reviews them (SQL snippets in
--      supabase/queries/moderation/). Limit 10 per 24 h
--      (SS006, hint 'reports'). A reported message's text is copied at
--      report time, so the evidence stays if the message is deleted.
--   5. Profile fields: users.bio (≤ 300), users.vehicle_model (≤ 60),
--      users.vehicle_colour (≤ 30), readable by signed-in users like the
--      name. The plate is private: public.vehicle_plates, owner only;
--      ride_driver_plate(ride) shows it to the ride's accepted passengers
--      only (like the phone, 0006).
--   6. export_my_data() adds the account record, the plate, reports made
--      and the users one blocked (format 'sureseat-export-2').
--   7. ride_contacts() also hides the phone between blocked users.
--
-- Not in this file: profile photos. The SQL Editor's role doesn't own
-- storage.objects (pre-check 13, 2026-11-23), so the 'avatars' bucket and
-- its four policies are created in the dashboard after this migration
-- (docs/setup/avatars-storage.md; the upload and update policies call
-- private.is_banned, created here) and checked by query 16.
--
-- Old build (1.0.0+1, Play internal testing) after 0007: nothing changes for
-- it (new tables and columns only; it never sends the new metadata, so its
-- sign-ups get an account record with nulls).
--
-- Prerequisites:
--   • 0000–0006 applied.
--   • supabase/queries/13_checks_before_0007.sql: every row as expected.
--
-- Destructive or behaviour-narrowing statements (everything else only adds):
--   • CREATE OR REPLACE handle_new_user() (0002): same profile row as
--     before, plus the account record.
--   • CREATE OR REPLACE private.rate_limit() (0006): same limits, plus
--     reports.
--   • CREATE OR REPLACE ride_contacts() (0006): same, minus blocked pairs.
--   • CREATE OR REPLACE export_my_data() (0006): same keys, plus new ones.
--   • New BEFORE triggers on rides, bookings, conversations, messages,
--     users, user_contacts: refuse writes from a banned user (no user is
--     banned today) and, on bookings, conversations and messages, between
--     blocked users (nobody has blocked anyone yet). Nothing is refused
--     today that was accepted yesterday.
--   Nothing is deleted or updated by this file except the backfill INSERT
--   of one account record per existing user.
--
-- Error codes the app reads (in addition to SS001–SS007):
--   SS008 account_banned
--
-- Not covered here (later): account deletion doesn't remove the user's
-- photo from Storage (Supabase refuses direct deletes from storage tables:
-- the app deletes avatars/<id>/ through the Storage API before calling
-- delete_my_account); search doesn't hide a blocked driver's rides (the app
-- filters them).
--
-- One transaction: if any statement fails, nothing changes.
-- Rollback: supabase/queries/15_rollback_0007.sql (summary at the end).
-- ─────────────────────────────────────────────────────────────────────────────

begin;

-- ── 1. Account record ────────────────────────────────────────────────────────
create table public.user_account (
  user_id            uuid primary key references public.users (id) on delete cascade,
  terms_version      text
    constraint user_account_terms_version_check
      check (terms_version ~ '^[0-9A-Za-z._-]{1,20}$'),
  terms_accepted_at  timestamptz,
  adult_confirmed_at timestamptz,
  banned_at          timestamptz,
  ban_reason         text
    constraint user_account_ban_reason_check check (char_length(ban_reason) <= 500),
  created_at         timestamptz not null default now()
);

alter table public.user_account enable row level security;
revoke all on public.user_account from public, anon, authenticated;
grant select on public.user_account to authenticated;

create policy "user_account: owner reads"
  on public.user_account for select to authenticated
  using (user_id = (select auth.uid()));
-- No insert/update/delete policy: only handle_new_user() and Adam write.

-- Existing accounts: a record with nulls (no terms existed when they signed
-- up). Pre-check row 3 gives the expected count.
insert into public.user_account (user_id)
select u.id from public.users u
on conflict (user_id) do nothing;

-- Sign-up: the profile row (as in 0002) and the account record, from the
-- metadata the app sends (terms_version, adult_confirmed). A version that
-- isn't a short code is ignored rather than refusing the sign-up.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_version text := new.raw_user_meta_data ->> 'terms_version';
  v_adult boolean := coalesce(
    (new.raw_user_meta_data ->> 'adult_confirmed') = 'true', false);
begin
  insert into public.users (id, full_name)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
             split_part(new.email, '@', 1))
  )
  on conflict (id) do nothing;

  if v_version !~ '^[0-9A-Za-z._-]{1,20}$' then
    v_version := null;
  end if;
  insert into public.user_account (user_id, terms_version, terms_accepted_at,
                                   adult_confirmed_at)
  values (new.id, v_version,
          case when v_version is not null then now() end,
          case when v_adult then now() end)
  on conflict (user_id) do nothing;
  return new;
end;
$$;

-- ── 2. Bans ──────────────────────────────────────────────────────────────────
create function private.is_banned(p_uid uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (select 1 from public.user_account a
                 where a.user_id = p_uid and a.banned_at is not null)
$$;

-- Runs as the caller (not security definer), so current_user tells a write
-- from the app ('authenticated') from one inside a database function
-- ('postgres': cancel_booking, cancel_ride, delete_my_account...).
create function private.refuse_banned()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null or not private.is_banned(v_uid) then
    return new;
  end if;
  -- New content, by any path (request_booking inserts as postgres).
  if tg_op = 'INSERT' then
    raise exception 'account_banned' using errcode = 'SS008';
  end if;
  -- Accepting a passenger (accept_booking, or the old build's direct write).
  if tg_table_name = 'bookings' then
    if new.status = 'accepted' and old.status is distinct from 'accepted' then
      raise exception 'account_banned' using errcode = 'SS008';
    end if;
    return new;
  end if;
  -- Direct edits from the app (own rides, profile, phone, plate).
  -- Cancelling and deleting the account go through database functions.
  if current_user in ('authenticated', 'anon') then
    raise exception 'account_banned' using errcode = 'SS008';
  end if;
  return new;
end;
$$;

-- ── 3. Blocks ────────────────────────────────────────────────────────────────
create table public.blocks (
  blocker_id uuid not null default auth.uid()
    references public.users (id) on delete cascade,
  blocked_id uuid not null references public.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint blocks_not_self_check check (blocker_id <> blocked_id)
);
create index blocks_blocked_idx on public.blocks (blocked_id);

alter table public.blocks enable row level security;
revoke all on public.blocks from public, anon, authenticated;
grant select, insert, delete on public.blocks to authenticated;

-- The blocked person never sees the row.
create policy "blocks: blocker reads"
  on public.blocks for select to authenticated
  using (blocker_id = (select auth.uid()));
create policy "blocks: blocker adds"
  on public.blocks for insert to authenticated
  with check (blocker_id = (select auth.uid()));
create policy "blocks: blocker removes"
  on public.blocks for delete to authenticated
  using (blocker_id = (select auth.uid()));

-- Either way round: a block cuts both directions.
create function private.blocked_between(p_a uuid, p_b uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select p_a is not null and p_b is not null and exists (
    select 1 from public.blocks k
    where (k.blocker_id = p_a and k.blocked_id = p_b)
       or (k.blocker_id = p_b and k.blocked_id = p_a))
$$;

-- Bookings, threads and messages between blocked users. Runs as the caller;
-- the helpers read the ride and the thread whatever RLS shows.
create function private.ride_driver(p_ride_id uuid)
returns uuid
language sql stable security definer
set search_path = ''
as $$
  select r.driver_id from public.rides r where r.id = p_ride_id
$$;

create function private.conversation_blocked(p_conversation_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversations c
    join public.rides r on r.id = c.ride_id
    where c.id = p_conversation_id
      and private.blocked_between(r.driver_id, c.passenger_id))
$$;

create function private.refuse_blocked()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  case tg_table_name
    when 'bookings' then
      if (tg_op = 'INSERT'
          or (new.status = 'accepted' and old.status is distinct from 'accepted'))
         and private.blocked_between(private.ride_driver(new.ride_id),
                                     new.passenger_id) then
        raise exception 'ride_not_bookable' using errcode = 'SS002';
      end if;
    when 'conversations' then
      if private.blocked_between(private.ride_driver(new.ride_id),
                                 new.passenger_id) then
        raise exception 'not_allowed' using errcode = '42501';
      end if;
    when 'messages' then
      if private.conversation_blocked(new.conversation_id) then
        raise exception 'not_allowed' using errcode = '42501';
      end if;
  end case;
  return new;
end;
$$;

-- The phone stays hidden between blocked users (0006's function, plus the
-- last condition).
create or replace function public.ride_contacts(p_ride_id uuid)
returns table (user_id uuid, phone text)
language sql stable security definer
set search_path = ''
as $$
  select c.user_id, c.phone
  from public.rides r
  join public.bookings b
    on b.ride_id = r.id and b.status in ('accepted', 'completed')
  join public.user_contacts c
    on c.user_id = case when r.driver_id = auth.uid() then b.passenger_id
                        else r.driver_id end
  where r.id = p_ride_id
    and r.status in ('scheduled', 'completed')
    and (r.driver_id = auth.uid() or b.passenger_id = auth.uid())
    and not private.blocked_between(r.driver_id, b.passenger_id)
$$;

-- ── 4. Reports ───────────────────────────────────────────────────────────────
create table public.reports (
  id               uuid primary key default gen_random_uuid(),
  -- Kept (null) when the reporter or the target deletes their account:
  -- the report stays for moderation.
  reporter_id      uuid default auth.uid()
    references public.users (id) on delete set null,
  reported_user_id uuid references public.users (id) on delete set null,
  ride_id          uuid references public.rides (id) on delete set null,
  message_id       uuid references public.messages (id) on delete set null,
  message_excerpt  text,
  reason           text not null
    constraint reports_reason_check check (reason in
      ('spam', 'harassment', 'inappropriate', 'dangerous_driving',
       'no_show', 'fake_profile', 'scam', 'other')),
  details          text
    constraint reports_details_check check (char_length(details) <= 1000),
  status           text not null default 'open'
    constraint reports_status_check check (status in
      ('open', 'actioned', 'dismissed')),
  created_at       timestamptz not null default now(),
  reviewed_at      timestamptz,
  moderator_note   text
    constraint reports_moderator_note_check check (char_length(moderator_note) <= 1000)
);
create index reports_reporter_created_idx on public.reports (reporter_id, created_at);
create index reports_open_idx on public.reports (created_at) where status = 'open';

alter table public.reports enable row level security;
revoke all on public.reports from public, anon, authenticated;
grant select, insert on public.reports to authenticated;

create policy "reports: reporter reads own"
  on public.reports for select to authenticated
  using (reporter_id = (select auth.uid()));
-- At least one target; never oneself; a ride or message the reporter can
-- see (the subqueries run under the reporter's RLS); nothing a moderator
-- fills in.
create policy "reports: reporter files one"
  on public.reports for insert to authenticated
  with check (
    reporter_id = (select auth.uid())
    and num_nonnulls(reported_user_id, ride_id, message_id) >= 1
    and reported_user_id is distinct from (select auth.uid())
    and (ride_id is null
         or exists (select 1 from public.rides r where r.id = reports.ride_id))
    and (message_id is null
         or exists (select 1 from public.messages m where m.id = reports.message_id))
    and status = 'open'
    and reviewed_at is null
    and moderator_note is null
  );
-- No update/delete policy: only the operator changes a report (SQL snippets).

-- The reported message's text, copied when the report is filed.
create function private.reports_before_insert()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  new.message_excerpt := null;
  if new.message_id is not null then
    select left(m.content, 1000) into new.message_excerpt
    from public.messages m where m.id = new.message_id;
  end if;
  return new;
end;
$$;

-- Rate limits (0006's function, plus reports: 10 per 24 h).
create or replace function private.rate_limit()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_count integer;
  v_max integer;
begin
  if v_uid is null then
    return new;
  end if;
  case tg_table_name
    when 'rides' then
      v_max := 10;
      select count(*) into v_count from public.rides
      where driver_id = v_uid and created_at > now() - interval '24 hours';
    when 'bookings' then
      v_max := 20;
      select count(*) into v_count from public.bookings
      where passenger_id = v_uid and created_at > now() - interval '1 hour';
    when 'conversations' then
      v_max := 20;
      select count(*) into v_count from public.conversations c
      where c.created_at > now() - interval '24 hours'
        and (c.passenger_id = v_uid
             or exists (select 1 from public.rides r
                        where r.id = c.ride_id and r.driver_id = v_uid));
    when 'messages' then
      v_max := 30;
      select count(*) into v_count from public.messages
      where sender_id = v_uid and created_at > now() - interval '1 minute';
    when 'reports' then
      v_max := 10;
      select count(*) into v_count from public.reports
      where reporter_id = v_uid and created_at > now() - interval '24 hours';
  end case;
  if v_count >= v_max then
    raise exception 'rate_limited' using errcode = 'SS006', hint = tg_table_name;
  end if;
  return new;
end;
$$;

-- ── 5. Profile fields and the private plate ─────────────────────────────────
alter table public.users
  add column bio text
    constraint users_bio_check check (char_length(bio) <= 300),
  add column vehicle_model text
    constraint users_vehicle_model_check check (char_length(vehicle_model) <= 60),
  add column vehicle_colour text
    constraint users_vehicle_colour_check check (char_length(vehicle_colour) <= 30);

create table public.vehicle_plates (
  user_id    uuid primary key references public.users (id) on delete cascade,
  plate      text not null
    constraint vehicle_plates_plate_check
      check (char_length(btrim(plate)) between 2 and 20),
  updated_at timestamptz not null default now()
);

alter table public.vehicle_plates enable row level security;
revoke all on public.vehicle_plates from public, anon, authenticated;
grant select, insert, update, delete on public.vehicle_plates to authenticated;

create policy "vehicle_plates: owner reads"
  on public.vehicle_plates for select to authenticated
  using (user_id = (select auth.uid()));
create policy "vehicle_plates: owner adds"
  on public.vehicle_plates for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy "vehicle_plates: owner changes"
  on public.vehicle_plates for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy "vehicle_plates: owner removes"
  on public.vehicle_plates for delete to authenticated
  using (user_id = (select auth.uid()));

-- The driver's plate, for a passenger accepted on that ride (not blocked).
create function public.ride_driver_plate(p_ride_id uuid)
returns text
language sql stable security definer
set search_path = ''
as $$
  select p.plate
  from public.rides r
  join public.vehicle_plates p on p.user_id = r.driver_id
  where r.id = p_ride_id
    and r.status in ('scheduled', 'completed')
    and exists (select 1 from public.bookings b
                where b.ride_id = r.id
                  and b.passenger_id = auth.uid()
                  and b.status in ('accepted', 'completed'))
    and not private.blocked_between(r.driver_id, auth.uid())
$$;

-- ── 6. Data export ───────────────────────────────────────────────────────────
-- 0006's document, plus the account record, the plate, the reports made and
-- the users one blocked (their ids only: who they are is their data).
create or replace function public.export_my_data()
returns jsonb
language sql stable security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'format', 'sureseat-export-2',
    'exported_at', now(),
    'account', (select jsonb_build_object('id', a.id, 'email', a.email,
                                          'created_at', a.created_at,
                                          'last_sign_in_at', a.last_sign_in_at)
                from auth.users a where a.id = auth.uid()),
    'account_record', (select to_jsonb(x) - 'user_id'
                       from public.user_account x where x.user_id = auth.uid()),
    'profile', (select to_jsonb(u) - 'phone_number'
                from public.users u where u.id = auth.uid()),
    'phone', (select to_jsonb(c) from public.user_contacts c
              where c.user_id = auth.uid()),
    'vehicle_plate', (select to_jsonb(p) - 'user_id' from public.vehicle_plates p
                      where p.user_id = auth.uid()),
    'rides_as_driver', coalesce((select jsonb_agg(to_jsonb(r) - 'driver_rating' - 'avatar_color'
                                                  order by r.departure_at)
                                 from public.rides r where r.driver_id = auth.uid()), '[]'),
    'bookings', coalesce((select jsonb_agg(to_jsonb(b) order by b.created_at)
                          from public.bookings b where b.passenger_id = auth.uid()), '[]'),
    'conversations', coalesce((select jsonb_agg(to_jsonb(c) order by c.created_at)
                               from public.conversations c
                               where c.passenger_id = auth.uid()
                                  or exists (select 1 from public.rides r
                                             where r.id = c.ride_id
                                               and r.driver_id = auth.uid())), '[]'),
    'messages_sent', coalesce((select jsonb_agg(jsonb_build_object(
                                 'id', m.id, 'conversation_id', m.conversation_id,
                                 'content', m.content, 'created_at', m.created_at)
                                 order by m.created_at)
                               from public.messages m where m.sender_id = auth.uid()), '[]'),
    'reports_made', coalesce((select jsonb_agg(jsonb_build_object(
                                'id', r.id, 'reported_user_id', r.reported_user_id,
                                'ride_id', r.ride_id, 'message_id', r.message_id,
                                'reason', r.reason, 'details', r.details,
                                'status', r.status, 'created_at', r.created_at)
                                order by r.created_at)
                              from public.reports r where r.reporter_id = auth.uid()), '[]'),
    'blocked_users', coalesce((select jsonb_agg(jsonb_build_object(
                                 'user_id', k.blocked_id, 'since', k.created_at)
                                 order by k.created_at)
                               from public.blocks k where k.blocker_id = auth.uid()), '[]')
  )
  where auth.uid() is not null
$$;

-- ── 7. Triggers ──────────────────────────────────────────────────────────────
-- BEFORE triggers fire in name order; a ban is checked before the rest.
create trigger a_refuse_banned
  before insert or update on public.rides
  for each row execute function private.refuse_banned();
create trigger a_refuse_banned
  before insert or update on public.bookings
  for each row execute function private.refuse_banned();
create trigger a_refuse_banned
  before insert on public.conversations
  for each row execute function private.refuse_banned();
create trigger a_refuse_banned
  before insert on public.messages
  for each row execute function private.refuse_banned();
create trigger a_refuse_banned
  before update on public.users
  for each row execute function private.refuse_banned();
create trigger a_refuse_banned
  before insert or update on public.user_contacts
  for each row execute function private.refuse_banned();
create trigger a_refuse_banned
  before insert or update on public.vehicle_plates
  for each row execute function private.refuse_banned();
create trigger a_refuse_banned
  before insert on public.reports
  for each row execute function private.refuse_banned();

create trigger b_refuse_blocked
  before insert or update on public.bookings
  for each row execute function private.refuse_blocked();
create trigger b_refuse_blocked
  before insert on public.conversations
  for each row execute function private.refuse_blocked();
create trigger b_refuse_blocked
  before insert on public.messages
  for each row execute function private.refuse_blocked();

create trigger reports_rate_limit
  before insert on public.reports
  for each row execute function private.rate_limit();
create trigger reports_before_insert
  before insert on public.reports
  for each row execute function private.reports_before_insert();

-- ── 8. Privileges ────────────────────────────────────────────────────────────
revoke all on function public.ride_driver_plate(uuid) from public, anon;
grant execute on function public.ride_driver_plate(uuid) to authenticated;
-- handle_new_user keeps 0002's grants (none): CREATE OR REPLACE keeps them.

revoke all on function
  private.is_banned(uuid),
  private.refuse_banned(),
  private.blocked_between(uuid, uuid),
  private.ride_driver(uuid),
  private.conversation_blocked(uuid),
  private.refuse_blocked(),
  private.reports_before_insert()
  from public, anon, authenticated;
-- What runs as the signed-in user (triggers, policies and what they call;
-- private.is_banned also by the photo policies, docs/setup/avatars-storage.md).
grant execute on function
  private.is_banned(uuid),
  private.refuse_banned(),
  private.blocked_between(uuid, uuid),
  private.ride_driver(uuid),
  private.conversation_blocked(uuid),
  private.refuse_blocked(),
  private.reports_before_insert()
  to authenticated;

commit;

-- Read-only summary of the result.
select (select count(*) from public.users)                                  as users,
       (select count(*) from public.user_account)                           as account_records,
       (select count(*) from public.user_account where banned_at is not null) as banned;


-- ─────────────────────────────────────────────────────────────────────────────
-- Verification (read-only, after applying): supabase/queries/14_verify_0007.sql
--
-- Rollback: supabase/queries/15_rollback_0007.sql, one transaction. Drops
-- the triggers, policies, tables (user_account, blocks, reports,
-- vehicle_plates: their rows are lost), the new columns (bio, vehicle model
-- and colour) and functions; puts back 0002's handle_new_user and 0006's
-- rate_limit, ride_contacts and export_my_data. If the photo policies
-- exist, delete them in the dashboard first (they call private.is_banned,
-- which the rollback drops; steps in that file).
-- ─────────────────────────────────────────────────────────────────────────────
