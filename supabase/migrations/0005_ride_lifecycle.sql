-- ─────────────────────────────────────────────────────────────────────────────
-- SureSeat: 0005 ride lifecycle (EXPAND only).   STATUS: APPLIED 2026-11-19 (SQL Editor, approved)
--   Pre-check 05: 16/16 as expected. Summary: rides 7, completed 7, without
--   city ids 0, bookings expired 2, cron jobs 2. Verify 06: 18/18 as expected,
--   the lifecycle job succeeded on its first scheduled run.
--
-- Purpose: the ride lifecycle, enforced server side:
--   1. rides get a real departure (departure_at timestamptz, Africa/Tunis),
--      a status (scheduled / cancelled / completed; "full" is derived from
--      available_seats = 0), seats_total, price_tnd numeric, city ids
--      (origin/destination locality + governorate), an estimated duration,
--      a meeting point (text + nullable lat/lng for a future map), preferences and a
--      cancellation reason. All backfilled from the old text columns.
--   2. bookings get seats (default 1), cancel_reason, cancelled_by
--      ('passenger' / 'driver'), cancelled_at, and the statuses 'expired'
--      and 'completed'.
--   3. View public.rides_public: rides with the driver's name and initials
--      read from public.users, not from columns the client writes.
--   4. RPCs (SECURITY DEFINER, check auth.uid(), lock the ride row first):
--      request_booking, accept_booking, reject_booking, cancel_booking,
--      cancel_ride. Every seat change happens under that lock.
--   5. Guard triggers: a client can no longer change rides.status,
--      available_seats or the cancellation columns (its change is ignored),
--      can change only bookings.status, and only pending → accepted/rejected
--      by the driver, which takes the seat under the same ride lock as the
--      RPCs. After the first accepted booking (or once a ride is cancelled
--      or completed) only the description can change.
--   6. pg_cron job every 5 minutes: pending requests expire at departure;
--      rides complete at departure + duration (6 h when unknown) + 2 h, and
--      their accepted bookings with them. A daily job purges cron logs > 7 days.
--
-- Why guard triggers and not a column REVOKE (yet): versionCode 1 on Play
-- internal testing still accepts by writing rides.available_seats, then
-- bookings.status. A REVOKE would make that write fail with an error. With
-- the triggers the old build keeps working: its seat write has no effect,
-- and its status write takes the seat atomically. The REVOKE comes with the
-- contract migration, once no build writes those columns.
--
-- Old build (1.0.0+1) after 0005, statement by statement: publish (insert
-- with the text columns: the trigger fills the new ones), search, request
-- (direct insert, still allowed, now also refused on past/cancelled/full
-- rides), accept/refuse, delete ride, history: all keep working. Two visible
-- differences: cancelled/completed rides are hidden from users who are not
-- in them, and an 'expired' or 'completed' booking shows the old app's
-- fallback status label.
--
-- Prerequisites:
--   • 0000–0004 applied.
--   • supabase/queries/05_checks_before_0005.sql: rows 3–7, 10, 12 = 0,
--     row 1 shows pg_cron available, row 2 = 1.
--   • If CREATE EXTENSION pg_cron fails here (permission), the whole file
--     rolls back: enable it in the dashboard (Database → Extensions →
--     search "pg_cron" → toggle on → Enable), then run this file again.
--
-- Destructive or behaviour-narrowing statements (everything else only adds):
--   • DROP CONSTRAINT bookings_status_check, re-added at once with two more
--     values ('expired', 'completed').
--   • ALTER POLICY "rides: signed-in users read rides": cancelled/completed
--     rides become visible only to their driver and to users who booked or
--     wrote about them (scheduled rides stay visible to every signed-in user).
--   • ALTER POLICY "bookings: passenger requests a seat": also refuses past,
--     cancelled and too-full rides, and any cancellation field.
--   • Step 10 runs the lifecycle once: pending requests on departed rides
--     become 'expired', rides past departure + 8 h become 'completed' and
--     their accepted bookings 'completed'. Nothing is deleted.
--   • Scheduled job 'sureseat-cron-log-purge': DELETE of cron.job_run_details
--     rows older than 7 days (pg_cron's own log, no app data).
-- No table, column or app row is dropped or deleted.
--
-- Error codes the app reads (PostgREST returns them as "code"):
--   SS001 ride_full · SS002 ride not bookable / not active (departed,
--   cancelled, completed) · SS003 booking no longer pending / active ·
--   SS004 ride locked (accepted booking) · SS005 invalid input ·
--   42501 not allowed · P0002 not found · 23505 already requested.
--
-- One transaction: if any statement fails, nothing changes.
-- Rollback: at the end of this file.
-- ─────────────────────────────────────────────────────────────────────────────

begin;

-- ── 0. pg_cron ───────────────────────────────────────────────────────────────
create extension if not exists pg_cron;   -- installs into pg_catalog, schema cron
-- As in Supabase's pg_cron guide; no-ops if postgres already has them.
grant usage on schema cron to postgres;
grant all privileges on all tables in schema cron to postgres;

-- ── 1. Private schema for helpers (not exposed by the API) ──────────────────
-- PostgREST exposes only public (and graphql_public): nothing in private can
-- be called over HTTP. authenticated needs USAGE because RLS policies and
-- the guard triggers run as the signed-in user and call these helpers.
create schema private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

-- "8:30", "08h30", "8:30 PM", "٨:٣٠ م" → time. Null when unreadable.
create function private.legacy_time(p text)
returns time
language plpgsql immutable
set search_path = ''
as $$
declare
  s text := translate(coalesce(p, ''), '٠١٢٣٤٥٦٧٨٩', '0123456789');
  m text[] := regexp_match(s, '(\d{1,2})\s*[:hH.]\s*(\d{2})');
  h integer;
  mi integer;
begin
  if m is null then
    return null;
  end if;
  h := m[1]::integer;
  mi := m[2]::integer;
  if s ~* '(pm|م)' and h < 12 then
    h := h + 12;
  elsif s ~* '(am|ص)' and h = 12 then
    h := 0;
  end if;
  if h > 23 or mi > 59 then
    return null;
  end if;
  return make_time(h, mi, 0);
end;
$$;

-- "10 DT", "10,5 TND", "١٠ د.ت" → 10.00 / 10.50. Null when there is no number.
create function private.legacy_price(p text)
returns numeric
language plpgsql immutable
set search_path = ''
as $$
declare
  m text[] := regexp_match(
    translate(coalesce(p, ''), '٠١٢٣٤٥٦٧٨٩٫', '0123456789.'),
    '(\d+(?:[.,]\d+)?)');
begin
  if m is null then
    return null;
  end if;
  return round(replace(m[1], ',', '.')::numeric, 2);
end;
$$;

-- Governorate name (the old app's 24 choices) → {governorate id, locality id
-- of its capital}. Ids: 'tn-<gov>' and 'tn-<gov>-<town>';
-- the app's localities file must use the same ids for these 24 capitals.
create function private.legacy_city(p_name text)
returns text[]
language sql immutable
set search_path = ''
as $$
  select array[m.gov, m.gov || '-' || m.town]
  from (values
    ('ariana', 'tn-ariana', 'ariana'),
    ('ben arous', 'tn-ben-arous', 'ben-arous'),
    ('bizerte', 'tn-bizerte', 'bizerte'),
    ('beja', 'tn-beja', 'beja'),
    ('gabes', 'tn-gabes', 'gabes'),
    ('gafsa', 'tn-gafsa', 'gafsa'),
    ('jendouba', 'tn-jendouba', 'jendouba'),
    ('kairouan', 'tn-kairouan', 'kairouan'),
    ('kasserine', 'tn-kasserine', 'kasserine'),
    ('kebili', 'tn-kebili', 'kebili'),
    ('la manouba', 'tn-manouba', 'manouba'),
    ('manouba', 'tn-manouba', 'manouba'),
    ('le kef', 'tn-kef', 'kef'),
    ('el kef', 'tn-kef', 'kef'),
    ('kef', 'tn-kef', 'kef'),
    ('mahdia', 'tn-mahdia', 'mahdia'),
    ('monastir', 'tn-monastir', 'monastir'),
    ('medenine', 'tn-medenine', 'medenine'),
    ('nabeul', 'tn-nabeul', 'nabeul'),
    ('sfax', 'tn-sfax', 'sfax'),
    ('sidi bouzid', 'tn-sidi-bouzid', 'sidi-bouzid'),
    ('siliana', 'tn-siliana', 'siliana'),
    ('sousse', 'tn-sousse', 'sousse'),
    ('tataouine', 'tn-tataouine', 'tataouine'),
    ('tozeur', 'tn-tozeur', 'tozeur'),
    ('tunis', 'tn-tunis', 'tunis'),
    ('zaghouan', 'tn-zaghouan', 'zaghouan')
  ) as m(name, gov, town)
  where m.name = lower(translate(btrim(p_name),
                                 'éèêëàâäîïôöûüçÉÈÊ', 'eeeeaaaiioouuceee'))
$$;

-- ── 2. New columns (all nullable or with a default: old writers still work) ─
alter table public.rides
  add column departure_at     timestamptz,
  add column est_duration_min integer
    constraint rides_est_duration_check check (est_duration_min between 1 and 1440),
  add column status           text not null default 'scheduled'
    constraint rides_status_check check (status in ('scheduled', 'cancelled', 'completed')),
  add column seats_total      integer,
  add column price_tnd        numeric(7, 2),
  add column origin_id        text,
  add column destination_id   text,
  add column origin_gov       text,
  add column destination_gov  text,
  add column meeting_point    text
    constraint rides_meeting_point_check check (char_length(meeting_point) <= 200),
  add column meeting_lat      double precision
    constraint rides_meeting_lat_check check (meeting_lat between -90 and 90),
  add column meeting_lng      double precision
    constraint rides_meeting_lng_check check (meeting_lng between -180 and 180),
  add column has_ac           boolean,
  add column luggage          text
    constraint rides_luggage_check check (luggage in ('small', 'medium', 'large')),
  add column smoking_allowed  boolean,
  add column pets_allowed     boolean,
  add column max_two_back     boolean,
  add column cancel_reason    text
    constraint rides_cancel_reason_check check (char_length(cancel_reason) <= 300),
  add column cancelled_at     timestamptz;

alter table public.bookings
  add column seats         integer not null default 1
    constraint bookings_seats_check check (seats between 1 and 8),
  add column cancel_reason text
    constraint bookings_cancel_reason_check check (char_length(cancel_reason) <= 300),
  add column cancelled_by  text
    constraint bookings_cancelled_by_check check (cancelled_by in ('passenger', 'driver')),
  add column cancelled_at  timestamptz;

alter table public.bookings
  add constraint bookings_cancelled_by_status_check
  check (cancelled_by is null or status = 'cancelled');

-- Destructive: replaced at once by the same check with two more values.
alter table public.bookings drop constraint bookings_status_check;
alter table public.bookings
  add constraint bookings_status_check
  check (status in ('pending', 'accepted', 'rejected', 'cancelled', 'expired', 'completed'));

-- ── 3. Backfill rides from the old text columns ─────────────────────────────
-- Unreadable time → 12:00 (pre-check row 8). Unreadable price → abort below.
update public.rides r
set departure_at    = (r.ride_date + coalesce(private.legacy_time(r."time"), time '12:00'))
                        at time zone 'Africa/Tunis',
    price_tnd       = private.legacy_price(r.price),
    origin_gov      = (private.legacy_city(r.departure))[1],
    origin_id       = (private.legacy_city(r.departure))[2],
    destination_gov = (private.legacy_city(r.destination))[1],
    destination_id  = (private.legacy_city(r.destination))[2],
    seats_total     = least(8, greatest(1, r.available_seats + (
                        select count(*) from public.bookings b
                        where b.ride_id = r.id and b.status = 'accepted')))::integer;

do $$
declare
  bad integer;
begin
  select count(*) into bad from public.rides where price_tnd is null;
  if bad > 0 then
    raise exception '0005 aborted: % ride(s) with a price that has no number', bad;
  end if;
end $$;

alter table public.rides alter column departure_at set not null;
alter table public.rides alter column price_tnd    set not null;
alter table public.rides alter column seats_total  set not null;
alter table public.rides
  add constraint rides_seats_total_check check (seats_total between 1 and 8),
  add constraint rides_free_seats_check  check (available_seats <= seats_total),
  add constraint rides_price_tnd_check   check (price_tnd between 0 and 1000);

-- Search and the lifecycle job read scheduled rides by departure.
create index rides_scheduled_departure_idx
  on public.rides (departure_at) where status = 'scheduled';

-- ── 4. Helpers used by RLS policies, triggers and RPCs ──────────────────────
-- SECURITY DEFINER so that the rides policy can look at bookings and
-- conversations without RLS recursion (their policies look at rides).

-- Can the signed-in user request p_seats on this ride right now?
create function private.ride_bookable(p_ride_id uuid, p_seats integer)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.rides r
    where r.id = p_ride_id
      and r.driver_id is distinct from auth.uid()
      and r.status = 'scheduled'
      and r.departure_at > now()
      and r.available_seats >= p_seats)
$$;

-- Did the signed-in user book this ride or write to its driver about it?
create function private.is_ride_member(p_ride_id uuid)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (select 1 from public.bookings b
                 where b.ride_id = p_ride_id and b.passenger_id = auth.uid())
      or exists (select 1 from public.conversations c
                 where c.ride_id = p_ride_id and c.passenger_id = auth.uid())
$$;

-- Takes p_seats on a ride the signed-in user drives, under the ride row lock.
-- The only code that lowers available_seats.
create function private.take_seats(p_ride_id uuid, p_seats integer)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  r record;
begin
  select driver_id, status, departure_at, available_seats into r
  from public.rides where id = p_ride_id
  for update;
  if not found then
    raise exception 'ride_not_found' using errcode = 'P0002';
  end if;
  if r.driver_id is distinct from auth.uid() then
    raise exception 'not_the_driver' using errcode = '42501';
  end if;
  if r.status <> 'scheduled' or r.departure_at <= now() then
    raise exception 'ride_not_bookable' using errcode = 'SS002';
  end if;
  if r.available_seats < p_seats then
    raise exception 'ride_full' using errcode = 'SS001';
  end if;
  update public.rides
  set available_seats = available_seats - p_seats
  where id = p_ride_id;
end;
$$;

-- Locks the booking's ride row, then the booking, and returns the booking.
-- Every RPC on a booking starts here, so they all take locks in one order.
create function private.lock_booking(p_booking_id uuid)
returns public.bookings
language plpgsql security definer
set search_path = ''
as $$
declare
  v_ride_id uuid;
  v_booking public.bookings;
begin
  if auth.uid() is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select b.ride_id into v_ride_id from public.bookings b where b.id = p_booking_id;
  if not found then
    raise exception 'booking_not_found' using errcode = 'P0002';
  end if;
  perform 1 from public.rides r where r.id = v_ride_id for update;
  select * into v_booking from public.bookings b where b.id = p_booking_id for update;
  return v_booking;
end;
$$;

-- ── 5. Guard triggers ────────────────────────────────────────────────────────
-- "Client" = a request from the app (role authenticated/anon). Inside the
-- SECURITY DEFINER functions, the cron job and the SQL Editor the role is
-- postgres, so those writes are trusted.

create function private.rides_before_write()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  from_client constant boolean := current_user in ('authenticated', 'anon');
  local_departure timestamp;
  t time;
  city text[];
  taken integer;
  profile_name text;
begin
  -- 5a. Status, free seats and cancellation belong to the RPCs: a client's
  --     change to them has no effect (the old build's seat write included).
  if from_client then
    if tg_op = 'INSERT' then
      new.status := 'scheduled';
      new.cancel_reason := null;
      new.cancelled_at := null;
    else
      new.status := old.status;
      new.available_seats := old.available_seats;
      new.cancel_reason := old.cancel_reason;
      new.cancelled_at := old.cancelled_at;
      new.created_at := old.created_at;
    end if;
  end if;

  -- 5b. Departure: departure_at wins when the writer sets it, and the old
  --     ride_date/"time" follow; otherwise departure_at comes from them.
  if new.departure_at is not null
     and (tg_op = 'INSERT' or new.departure_at is distinct from old.departure_at) then
    local_departure := new.departure_at at time zone 'Africa/Tunis';
    new.ride_date := local_departure::date;
    new."time" := to_char(local_departure, 'HH24:MI');
  elsif tg_op = 'INSERT'
        or new.ride_date is distinct from old.ride_date
        or new."time" is distinct from old."time" then
    t := private.legacy_time(new."time");
    if t is null or new.ride_date is null then
      raise exception 'invalid_departure' using errcode = 'SS005';
    end if;
    new.departure_at := (new.ride_date + t) at time zone 'Africa/Tunis';
  end if;

  -- 5c. Price: same rule between price_tnd and the old text price.
  if new.price_tnd is not null
     and (tg_op = 'INSERT' or new.price_tnd is distinct from old.price_tnd) then
    new.price := trim_scale(new.price_tnd)::text || ' DT';
  elsif tg_op = 'INSERT' or new.price is distinct from old.price then
    new.price_tnd := private.legacy_price(new.price);
    if new.price_tnd is null then
      raise exception 'invalid_price' using errcode = 'SS005';
    end if;
  end if;

  -- 5d. City ids from the names, unless the writer sets the ids.
  if new.origin_id is null
     or (tg_op = 'UPDATE' and new.departure is distinct from old.departure
         and new.origin_id is not distinct from old.origin_id) then
    city := private.legacy_city(new.departure);
    new.origin_gov := city[1];
    new.origin_id := city[2];
  end if;
  if new.destination_id is null
     or (tg_op = 'UPDATE' and new.destination is distinct from old.destination
         and new.destination_id is not distinct from old.destination_id) then
    city := private.legacy_city(new.destination);
    new.destination_gov := city[1];
    new.destination_id := city[2];
  end if;

  -- 5e. Seats: a new ride starts with every seat free; changing seats_total
  --     keeps the accepted ones taken.
  if tg_op = 'INSERT' then
    new.seats_total := coalesce(new.seats_total, new.available_seats);
    new.available_seats := new.seats_total;
  elsif new.seats_total is distinct from old.seats_total then
    select coalesce(sum(b.seats), 0)::integer into taken
    from public.bookings b
    where b.ride_id = new.id and b.status = 'accepted';
    if new.seats_total < taken then
      raise exception 'ride_locked' using errcode = 'SS004';
    end if;
    new.available_seats := new.seats_total - taken;
  end if;

  -- 5f. Old columns a new writer may leave out (the view reads users anyway).
  if tg_op = 'INSERT' and (new.driver_name is null or new.driver_initials is null) then
    select u.full_name into profile_name from public.users u where u.id = new.driver_id;
    new.driver_name := coalesce(new.driver_name, profile_name, '');
    new.driver_initials := coalesce(new.driver_initials,
                                    upper(left(coalesce(btrim(profile_name), '?'), 1)));
  end if;

  -- 5g. After the first accepted booking, or once the ride is cancelled or
  --     completed, a client may change only the description.
  if from_client and tg_op = 'UPDATE'
     and (to_jsonb(new) - 'description') is distinct from (to_jsonb(old) - 'description')
     and (old.status <> 'scheduled'
          or exists (select 1 from public.bookings b
                     where b.ride_id = old.id and b.status = 'accepted')) then
    raise exception 'ride_locked' using errcode = 'SS004';
  end if;

  return new;
end;
$$;

create trigger rides_before_write
  before insert or update on public.rides
  for each row execute function private.rides_before_write();

-- Bookings: a client may change only the status, only from pending, only to
-- accepted or rejected (the RLS policy already limits this to the driver).
-- Accepting takes the seat under the ride lock (old build's accept path).
create function private.bookings_before_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;
  if (to_jsonb(new) - 'status') is distinct from (to_jsonb(old) - 'status') then
    raise exception 'booking_columns_locked' using errcode = '42501';
  end if;
  if new.status is not distinct from old.status then
    return new;
  end if;
  if old.status <> 'pending' or new.status not in ('accepted', 'rejected') then
    raise exception 'booking_not_pending' using errcode = 'SS003';
  end if;
  if new.status = 'accepted' then
    perform private.take_seats(old.ride_id, old.seats);
  end if;
  return new;
end;
$$;

create trigger bookings_before_update
  before update on public.bookings
  for each row execute function private.bookings_before_update();

-- ── 6. RLS policies (narrowed, see header) ──────────────────────────────────
alter policy "rides: signed-in users read rides" on public.rides
  using (
    status = 'scheduled'
    or driver_id = (select auth.uid())
    or private.is_ride_member(id)
  );

alter policy "bookings: passenger requests a seat" on public.bookings
  with check (
    passenger_id = (select auth.uid())
    and status = 'pending'
    and cancel_reason is null
    and cancelled_by is null
    and cancelled_at is null
    and private.ride_bookable(ride_id, seats)
  );

-- ── 7. rides_public: what the app reads from now on ─────────────────────────
-- security_invoker: the rides RLS above applies to whoever reads the view.
-- Driver name and initials come from users; driver_rating and avatar_color
-- (client-written) are not in it. ride_date, "time" and price are
-- here only until the contract migration.
create view public.rides_public
with (security_invoker = true)
as
select
  r.id,
  r.driver_id,
  u.full_name as driver_name,
  upper(left(btrim(u.full_name), 1))
    || coalesce(upper(left(nullif(split_part(btrim(u.full_name), ' ', 2), ''), 1)), '')
    as driver_initials,
  u.avatar_url as driver_avatar_url,
  r.departure,
  r.destination,
  r.origin_id,
  r.destination_id,
  r.origin_gov,
  r.destination_gov,
  r.departure_at,
  r.est_duration_min,
  r.status,
  (r.available_seats = 0) as is_full,
  r.available_seats,
  r.seats_total,
  r.price_tnd,
  r.meeting_point,
  r.meeting_lat,
  r.meeting_lng,
  r.has_ac,
  r.luggage,
  r.smoking_allowed,
  r.pets_allowed,
  r.max_two_back,
  r.is_daily,
  r.description,
  r.cancel_reason,
  r.cancelled_at,
  r.created_at,
  r.ride_date,
  r."time",
  r.price
from public.rides r
left join public.users u on u.id = r.driver_id;

revoke all on public.rides_public from public, anon, authenticated;
grant select on public.rides_public to authenticated;

-- ── 8. RPCs ──────────────────────────────────────────────────────────────────

-- Passenger asks for p_seats on a ride. A second active request on the same
-- ride fails with 23505 (bookings_active_request_key).
create function public.request_booking(p_ride_id uuid, p_seats integer default 1)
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
  if not found then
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

-- Driver accepts: takes the seats or fails with ride_full, atomically.
create function public.accept_booking(p_booking_id uuid)
returns public.bookings
language plpgsql security definer
set search_path = ''
as $$
declare
  v_booking public.bookings := private.lock_booking(p_booking_id);
begin
  if v_booking.status <> 'pending' then
    -- the driver check comes first in take_seats; repeat it here so a
    -- stranger learns nothing about the booking
    if not exists (select 1 from public.rides r
                   where r.id = v_booking.ride_id and r.driver_id = auth.uid()) then
      raise exception 'not_the_driver' using errcode = '42501';
    end if;
    raise exception 'booking_not_pending' using errcode = 'SS003';
  end if;
  perform private.take_seats(v_booking.ride_id, v_booking.seats);
  update public.bookings set status = 'accepted'
  where id = p_booking_id
  returning * into v_booking;
  return v_booking;
end;
$$;

create function public.reject_booking(p_booking_id uuid)
returns public.bookings
language plpgsql security definer
set search_path = ''
as $$
declare
  v_booking public.bookings := private.lock_booking(p_booking_id);
begin
  if not exists (select 1 from public.rides r
                 where r.id = v_booking.ride_id and r.driver_id = auth.uid()) then
    raise exception 'not_the_driver' using errcode = '42501';
  end if;
  if v_booking.status <> 'pending' then
    raise exception 'booking_not_pending' using errcode = 'SS003';
  end if;
  update public.bookings set status = 'rejected'
  where id = p_booking_id
  returning * into v_booking;
  return v_booking;
end;
$$;

-- The passenger withdraws, or the driver removes a passenger. An accepted
-- booking gives its seats back. Allowed while the ride is scheduled.
create function public.cancel_booking(p_booking_id uuid, p_reason text default null)
returns public.bookings
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_booking public.bookings := private.lock_booking(p_booking_id);
  v_ride public.rides;
  v_by text;
begin
  select * into v_ride from public.rides r where r.id = v_booking.ride_id;
  if v_uid = v_booking.passenger_id then
    v_by := 'passenger';
  elsif v_uid = v_ride.driver_id then
    v_by := 'driver';
  else
    raise exception 'not_a_member' using errcode = '42501';
  end if;
  if v_booking.status not in ('pending', 'accepted') then
    raise exception 'booking_not_active' using errcode = 'SS003';
  end if;
  if v_ride.status <> 'scheduled' then
    raise exception 'ride_not_active' using errcode = 'SS002';
  end if;
  if v_booking.status = 'accepted' then
    update public.rides
    set available_seats = least(seats_total, available_seats + v_booking.seats)
    where id = v_ride.id;
  end if;
  update public.bookings
  set status = 'cancelled',
      cancelled_by = v_by,
      cancel_reason = nullif(btrim(p_reason), ''),
      cancelled_at = now()
  where id = p_booking_id
  returning * into v_booking;
  return v_booking;
end;
$$;

-- The driver cancels the ride, with a reason. Its pending and accepted
-- bookings are cancelled with the same reason; nothing is deleted.
create function public.cancel_ride(p_ride_id uuid, p_reason text)
returns public.rides
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_reason text := nullif(btrim(p_reason), '');
  v_ride public.rides;
begin
  if v_uid is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  select * into v_ride from public.rides r where r.id = p_ride_id for update;
  if not found then
    raise exception 'ride_not_found' using errcode = 'P0002';
  end if;
  if v_ride.driver_id is distinct from v_uid then
    raise exception 'not_the_driver' using errcode = '42501';
  end if;
  if v_ride.status <> 'scheduled' then
    raise exception 'ride_not_active' using errcode = 'SS002';
  end if;
  if v_reason is null then
    raise exception 'reason_required' using errcode = 'SS005';
  end if;
  update public.bookings
  set status = 'cancelled',
      cancelled_by = 'driver',
      cancel_reason = v_reason,
      cancelled_at = now()
  where ride_id = p_ride_id and status in ('pending', 'accepted');
  update public.rides
  set status = 'cancelled',
      cancel_reason = v_reason,
      cancelled_at = now(),
      available_seats = seats_total
  where id = p_ride_id
  returning * into v_ride;
  return v_ride;
end;
$$;

-- ── 9. Function privileges ───────────────────────────────────────────────────
-- Default privileges would give every new function to anon.
revoke all on function
  public.request_booking(uuid, integer),
  public.accept_booking(uuid),
  public.reject_booking(uuid),
  public.cancel_booking(uuid, text),
  public.cancel_ride(uuid, text)
  from public, anon;
grant execute on function
  public.request_booking(uuid, integer),
  public.accept_booking(uuid),
  public.reject_booking(uuid),
  public.cancel_booking(uuid, text),
  public.cancel_ride(uuid, text)
  to authenticated;

revoke all on function
  private.legacy_time(text),
  private.legacy_price(text),
  private.legacy_city(text),
  private.ride_bookable(uuid, integer),
  private.is_ride_member(uuid),
  private.take_seats(uuid, integer),
  private.lock_booking(uuid),
  private.rides_before_write(),
  private.bookings_before_update()
  from public, anon, authenticated;
-- What runs as the signed-in user: policies and the two triggers (and what
-- the triggers call). Not reachable over HTTP: the schema is not exposed.
grant execute on function
  private.legacy_time(text),
  private.legacy_price(text),
  private.legacy_city(text),
  private.ride_bookable(uuid, integer),
  private.is_ride_member(uuid),
  private.take_seats(uuid, integer),
  private.rides_before_write(),
  private.bookings_before_update()
  to authenticated;

-- ── 10. Lifecycle job ────────────────────────────────────────────────────────
create function private.run_lifecycle()
returns void
language plpgsql security definer
set search_path = ''
as $$
begin
  -- Pending requests expire at departure.
  update public.bookings b
  set status = 'expired'
  from public.rides r
  where r.id = b.ride_id
    and b.status = 'pending'
    and r.departure_at <= now();

  -- Rides complete at departure + duration (6 h when unknown) + 2 h, and
  -- their accepted bookings with them.
  with done as (
    update public.rides
    set status = 'completed'
    where status = 'scheduled'
      and departure_at
          + make_interval(mins => coalesce(est_duration_min, 360))
          + interval '2 hours' <= now()
    returning id
  )
  update public.bookings b
  set status = 'completed'
  from done
  where b.ride_id = done.id and b.status = 'accepted';
end;
$$;

revoke all on function private.run_lifecycle() from public, anon, authenticated;

-- First run now: brings the existing rows to their real state (see header).
select private.run_lifecycle();

select cron.schedule('sureseat-lifecycle', '*/5 * * * *',
                     'select private.run_lifecycle()');
select cron.schedule('sureseat-cron-log-purge', '17 3 * * *',
                     $$delete from cron.job_run_details where end_time < now() - interval '7 days'$$);

commit;

-- Read-only summary of the result.
select (select count(*) from public.rides)                               as rides,
       (select count(*) from public.rides where status = 'completed')    as rides_completed,
       (select count(*) from public.rides where origin_id is null
                                             or destination_id is null)  as rides_without_city_ids,
       (select count(*) from public.bookings where status = 'expired')   as bookings_expired,
       (select count(*) from cron.job where jobname like 'sureseat-%')   as cron_jobs;


-- ─────────────────────────────────────────────────────────────────────────────
-- Verification (read-only, after applying): supabase/queries/06_verify_0005.sql
--
-- Rollback (only if something breaks; the old build works without 0005):
--   begin;
--   select cron.unschedule('sureseat-lifecycle');
--   select cron.unschedule('sureseat-cron-log-purge');
--   drop trigger rides_before_write on public.rides;
--   drop trigger bookings_before_update on public.bookings;
--   alter policy "rides: signed-in users read rides" on public.rides using (true);
--   alter policy "bookings: passenger requests a seat" on public.bookings
--     with check (passenger_id = (select auth.uid()) and status = 'pending'
--       and exists (select 1 from public.rides r where r.id = bookings.ride_id
--                   and r.driver_id is distinct from (select auth.uid())
--                   and r.available_seats > 0));
--   drop view public.rides_public;
--   drop function public.request_booking(uuid, integer), public.accept_booking(uuid),
--     public.reject_booking(uuid), public.cancel_booking(uuid, text),
--     public.cancel_ride(uuid, text);
--   drop schema private cascade;
--   update public.bookings set status = 'rejected' where status = 'expired';
--   update public.bookings set status = 'accepted' where status = 'completed';
--   update public.bookings set cancelled_by = null;
--   alter table public.bookings drop constraint bookings_status_check;
--   alter table public.bookings add constraint bookings_status_check
--     check (status in ('pending', 'accepted', 'rejected', 'cancelled'));
--   (the new columns can stay: nothing old reads them; dropping them is the
--    later contract step. pg_cron can stay installed.)
--   commit;
-- ─────────────────────────────────────────────────────────────────────────────
