-- ─────────────────────────────────────────────────────────────────────────────
-- SureSeat: 0006 hardening, private phone, account deletion and export.
--   STATUS: APPLIED 2026-11-23 (SQL Editor, approved). Pre-check 07: 15/15 as
--   expected (providers: email only; no driverless ride). Summary: phones
--   moved 0, rides with a code 1, bookings with a code 2, messages_legacy gone.
--   Verify 08: 15/15 as expected.
--
-- Purpose: hardening after a security audit:
--   1. Private phone: public.user_contacts (one row per user, phone
--      +216 and 8 digits, mobile prefixes 2/4/5/9), readable only by its
--      owner. ride_contacts(ride) reveals it to the other side of an
--      accepted booking only. users.phone_number is emptied and stays empty:
--      the old build's profile save is moved to user_contacts by a trigger.
--   2. Length and format checks: names, avatar URL, messages,
--      descriptions, the old text columns.
--   3. Server-side publishing rules the app already applies: departure in
--      the future (at most 180 days ahead), price per seat ≤ 100 TND; a
--      client can no longer touch driver_rating / avatar_color.
--   4. Rate limits per user: rides 10 per 24 h,
--      booking requests 20 per hour, new conversations 20 per 24 h, messages
--      30 per minute. Over the limit: error SS006.
--   5. Cancellation reason codes: rides and bookings get
--      cancel_reason_code (schedule_change, car_breakdown, other_transport,
--      other, account_deleted), shown in the reader's language;
--      cancel_reason becomes optional free text. The ready-made French,
--      English and Arabic labels already stored become codes; any other old
--      text stays as it is and is shown as written. cancel_ride and
--      cancel_booking take the code (new signatures).
--   6. Account deletion (a Google Play requirement): delete_my_account() checks a
--      sign-in less than 10 minutes old (any method: the app has only email
--      + password today, and a future OAuth or OTP user re-authenticates
--      the same way), cancels the user's future
--      rides and bookings (reason account_deleted, seats given back), then
--      deletes the auth user. Cascades: profile, phone, bookings, messages
--      and conversations go with it; rides stay for their passengers'
--      history with driver_id null (the column has always been nullable)
--      and no driver name or text. Such a ride can't be booked, edited,
--      deleted or written about: ride_bookable and the conversation and
--      message insert policies now require a driver.
--   7. Data export: export_my_data() returns everything stored about
--      the signed-in user as one JSON document (0007 adds reports, blocks,
--      terms). SQL functions instead of the planned Edge Functions: nothing
--      to deploy, no service-role key anywhere, and rls_check tests them.
--   8. Grants: anon loses every grant on app tables; nobody keeps
--      truncate / trigger / references / maintain; future tables, sequences
--      and functions in public are no longer granted to anon (or functions
--      to public) by default.
--   9. messages_legacy (4 old test messages from before 0004) is dropped.
--
-- Old build (1.0.0+1, Play internal testing) after 0006: publish, search,
-- request, accept/refuse, delete ride, chat and history keep working. Visible
-- differences: a phone number saved from its profile screen is stored
-- privately and the field shows empty afterwards; a ride dated in the past or
-- priced over 100 TND is refused; the limits above apply.
--
-- Prerequisites:
--   • 0000–0005 applied.
--   • supabase/queries/07_checks_before_0006.sql: rows 1–9 as expected
--     (rows 3–7 = 0, rows 8–9 = true). Rows 3–7 count rows the new checks
--     would refuse: if one is not 0, stop and send me the row.
--
-- Destructive or behaviour-narrowing statements (everything else only adds):
--   • UPDATE users SET phone_number = null for every user, after copying
--     each readable number to user_contacts (unreadable ones are dropped:
--     pre-check row 10 counts them).
--   • DROP TABLE public.messages_legacy (4 test messages).
--   • UPDATE rides / bookings: a stored reason equal to one of the app's
--     ready-made labels becomes its code (cancel_reason set to null).
--   • DROP FUNCTION cancel_booking(uuid, text) and cancel_ride(uuid, text),
--     replaced at once by versions that take a reason code. Only the dev
--     build (not on Play) calls them.
--   • Foreign keys re-created with ON DELETE: users → auth.users CASCADE,
--     bookings.passenger_id CASCADE, messages.sender_id CASCADE,
--     rides.driver_id SET NULL. Nothing is deleted by this file.
--   • REVOKE: anon on every app table; truncate/trigger/references/maintain
--     from authenticated; default privileges for anon (and public on
--     functions).
--   • ALTER POLICY "bookings: passenger requests a seat": also refuses a
--     reason code on insert.
--   • ALTER POLICY "conversations: passenger or driver starts one" and
--     "messages: conversation members send": refused on a ride without a
--     driver. CREATE OR REPLACE private.ride_bookable: same rule.
--
-- Error codes the app reads (in addition to 0005's SS001–SS005):
--   SS006 rate_limited (hint: rides / bookings / conversations / messages)
--   SS007 reauth_required (delete_my_account: sign in again first)
--
-- One transaction: if any statement fails, nothing changes.
-- Rollback: supabase/queries/09_rollback_0006.sql (complete, puts the phone
-- numbers back in users.phone_number); summary at the end of this file.
-- ─────────────────────────────────────────────────────────────────────────────

begin;

-- ── 1. Private phone ─────────────────────────────────────────────────────────

-- "22 123 456", "+216 22-123-456", "0021622123456" → '+21622123456'.
-- Null when it is not a Tunisian mobile number.
create function private.tn_mobile(p text)
returns text
language sql immutable
set search_path = ''
as $$
  select case
    when d ~ '^(00216|216)?[2459][0-9]{7}$' then '+216' || right(d, 8)
  end
  from (select regexp_replace(
                 translate(coalesce(p, ''), '٠١٢٣٤٥٦٧٨٩', '0123456789'),
                 '[^0-9]', '', 'g') as d) s
$$;

create table public.user_contacts (
  user_id    uuid primary key references public.users (id) on delete cascade,
  phone      text not null
    constraint user_contacts_phone_check check (phone ~ '^\+216[2459][0-9]{7}$'),
  updated_at timestamptz not null default now()
);

alter table public.user_contacts enable row level security;
revoke all on public.user_contacts from public, anon, authenticated;
grant select, insert, update, delete on public.user_contacts to authenticated;

create policy "user_contacts: owner reads"
  on public.user_contacts for select to authenticated
  using (user_id = (select auth.uid()));
create policy "user_contacts: owner adds"
  on public.user_contacts for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy "user_contacts: owner changes"
  on public.user_contacts for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy "user_contacts: owner removes"
  on public.user_contacts for delete to authenticated
  using (user_id = (select auth.uid()));

-- Existing numbers move to the private table (pre-check row 10 counts the
-- unreadable ones, which are dropped), then users.phone_number is emptied.
insert into public.user_contacts (user_id, phone)
select u.id, private.tn_mobile(u.phone_number)
from public.users u
where private.tn_mobile(u.phone_number) is not null;

update public.users set phone_number = null where phone_number is not null;

-- The old build saves a phone number with its profile: keep it private.
-- (On insert the profile row doesn't exist yet for the foreign key; sign-up
-- never sends a phone, so it is just dropped.)
create function private.users_before_write()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_phone text := private.tn_mobile(new.phone_number);
begin
  if new.phone_number is not null then
    if v_phone is not null and tg_op = 'UPDATE' then
      insert into public.user_contacts (user_id, phone)
      values (new.id, v_phone)
      on conflict (user_id) do update
        set phone = excluded.phone, updated_at = now();
    end if;
    new.phone_number := null;
  end if;
  return new;
end;
$$;

create trigger users_before_write
  before insert or update on public.users
  for each row execute function private.users_before_write();

alter table public.users
  add constraint users_phone_number_empty_check check (phone_number is null);

-- The other side's phone, for one ride: the driver sees the phones of the
-- passengers they accepted; an accepted passenger sees the driver's. Only
-- while the ride is scheduled or completed (not once it is cancelled).
create function public.ride_contacts(p_ride_id uuid)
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
$$;

-- ── 2. Length and format checks ─────────────────────────────────────
-- Pre-check rows 3–7 must be 0, otherwise the matching line fails and the
-- whole file rolls back.
alter table public.users
  add constraint users_full_name_check
    check (char_length(btrim(full_name)) between 1 and 80),
  add constraint users_avatar_url_check
    check (char_length(avatar_url) <= 500);

alter table public.messages
  add constraint messages_content_check
    check (char_length(btrim(content)) between 1 and 1000);

alter table public.rides
  add constraint rides_description_check
    check (char_length(description) <= 500),
  add constraint rides_old_text_check
    check (char_length(departure) <= 100
           and char_length(destination) <= 100
           and char_length(driver_name) <= 100
           and char_length(driver_initials) <= 10
           and char_length("time") <= 20
           and char_length(price) <= 30);

-- ── 3. Publishing rules on the server ────────────────────────────────────────
-- Runs after rides_before_write (triggers fire in name order), so
-- departure_at and price_tnd are already derived from the old columns.
create function private.rides_client_rules()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;
  -- Columns the view no longer shows, that only the old build wrote.
  if tg_op = 'UPDATE' then
    new.driver_rating := old.driver_rating;
    new.avatar_color := old.avatar_color;
    new.cancel_reason_code := old.cancel_reason_code;
  else
    new.cancel_reason_code := null;
  end if;
  if tg_op = 'INSERT' or new.departure_at is distinct from old.departure_at then
    if new.departure_at <= now() then
      raise exception 'departure_in_past' using errcode = 'SS005';
    end if;
    if new.departure_at > now() + interval '180 days' then
      raise exception 'departure_too_far' using errcode = 'SS005';
    end if;
  end if;
  if (tg_op = 'INSERT' or new.price_tnd is distinct from old.price_tnd)
     and new.price_tnd > 100 then
    raise exception 'price_too_high' using errcode = 'SS005';
  end if;
  return new;
end;
$$;

-- ── 4. Rate limits ───────────────────────────────────────────────────
-- Counts the signed-in user's own rows in the window, before each insert.
-- No user (cron, SQL Editor) means no limit. RPCs that insert as postgres
-- (request_booking) still carry the caller's auth.uid(), so they count.
create function private.rate_limit()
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
  end case;
  if v_count >= v_max then
    raise exception 'rate_limited' using errcode = 'SS006', hint = tg_table_name;
  end if;
  return new;
end;
$$;

-- The windows read these, newest rows first.
create index rides_driver_created_idx on public.rides (driver_id, created_at);
create index bookings_passenger_created_idx on public.bookings (passenger_id, created_at);
create index messages_sender_created_idx on public.messages (sender_id, created_at);

-- ── 5. Cancellation reason codes ─────────────────────────────────────────────
alter table public.rides
  add column cancel_reason_code text
    constraint rides_cancel_reason_code_check check (cancel_reason_code in
      ('schedule_change', 'car_breakdown', 'other_transport', 'other', 'account_deleted'));
alter table public.bookings
  add column cancel_reason_code text
    constraint bookings_cancel_reason_code_check check (cancel_reason_code in
      ('schedule_change', 'car_breakdown', 'other_transport', 'other', 'account_deleted'));

-- The app's ready-made labels (three languages) become codes.
create function private.legacy_reason_code(p text)
returns text
language sql immutable
set search_path = ''
as $$
  select case btrim(coalesce(p, ''))
    when 'Changement de programme' then 'schedule_change'
    when 'Change of plans' then 'schedule_change'
    when 'تغيّر في البرنامج' then 'schedule_change'
    when 'Problème de voiture' then 'car_breakdown'
    when 'Voiture en panne' then 'car_breakdown'
    when 'Car problem' then 'car_breakdown'
    when 'عطل في السيارة' then 'car_breakdown'
    when 'J''ai trouvé un autre moyen' then 'other_transport'
    when 'Found another way' then 'other_transport'
    when 'وجدت وسيلة أخرى' then 'other_transport'
  end
$$;

-- The guard triggers of 0005 skip non-client writes: these run as postgres.
update public.rides
set cancel_reason_code = private.legacy_reason_code(cancel_reason),
    cancel_reason = null
where private.legacy_reason_code(cancel_reason) is not null;
update public.bookings
set cancel_reason_code = private.legacy_reason_code(cancel_reason),
    cancel_reason = null
where private.legacy_reason_code(cancel_reason) is not null;

alter policy "bookings: passenger requests a seat" on public.bookings
  with check (
    passenger_id = (select auth.uid())
    and status = 'pending'
    and cancel_reason is null
    and cancel_reason_code is null
    and cancelled_by is null
    and cancelled_at is null
    and private.ride_bookable(ride_id, seats)
  );

-- rides_public gets the code (appended: a view's columns keep their order).
create or replace view public.rides_public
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
  r.price,
  r.cancel_reason_code
from public.rides r
left join public.users u on u.id = r.driver_id;

-- New signatures: a code, then optional free text (≤ 300).
drop function public.cancel_booking(uuid, text);
drop function public.cancel_ride(uuid, text);

-- The passenger withdraws, or the driver removes a passenger. Code and text
-- are optional. An accepted booking gives its seats back.
create function public.cancel_booking(p_booking_id uuid,
                                      p_reason_code text default null,
                                      p_reason text default null)
returns public.bookings
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_booking public.bookings := private.lock_booking(p_booking_id);
  v_ride public.rides;
  v_by text;
  v_text text := nullif(btrim(p_reason), '');
begin
  select * into v_ride from public.rides r where r.id = v_booking.ride_id;
  if v_uid = v_booking.passenger_id then
    v_by := 'passenger';
  elsif v_uid = v_ride.driver_id then
    v_by := 'driver';
  else
    raise exception 'not_a_member' using errcode = '42501';
  end if;
  if p_reason_code is not null and p_reason_code not in
       ('schedule_change', 'car_breakdown', 'other_transport', 'other') then
    raise exception 'invalid_reason' using errcode = 'SS005';
  end if;
  if char_length(v_text) > 300 then
    raise exception 'reason_too_long' using errcode = 'SS005';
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
      cancel_reason_code = p_reason_code,
      cancel_reason = v_text,
      cancelled_at = now()
  where id = p_booking_id
  returning * into v_booking;
  return v_booking;
end;
$$;

-- The driver cancels the ride: a code is required, and 'other' needs text.
-- Its pending and accepted bookings are cancelled with the same reason.
create function public.cancel_ride(p_ride_id uuid,
                                   p_reason_code text,
                                   p_reason text default null)
returns public.rides
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_text text := nullif(btrim(p_reason), '');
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
  if p_reason_code is null or p_reason_code not in
       ('schedule_change', 'car_breakdown', 'other_transport', 'other')
     or (p_reason_code = 'other' and v_text is null)
     or char_length(v_text) > 300 then
    raise exception 'reason_required' using errcode = 'SS005';
  end if;
  update public.bookings
  set status = 'cancelled',
      cancelled_by = 'driver',
      cancel_reason_code = p_reason_code,
      cancel_reason = v_text,
      cancelled_at = now()
  where ride_id = p_ride_id and status in ('pending', 'accepted');
  update public.rides
  set status = 'cancelled',
      cancel_reason_code = p_reason_code,
      cancel_reason = v_text,
      cancelled_at = now(),
      available_seats = seats_total
  where id = p_ride_id
  returning * into v_ride;
  return v_ride;
end;
$$;

-- ── 6. Account deletion ──────────────────────────────────────────────────────
-- A ride whose driver deleted their account (driver_id null) is cancelled
-- or already departed, so the status checks refuse it anyway; these make
-- the rule explicit.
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
      and r.available_seats >= p_seats)
$$;

alter policy "conversations: passenger or driver starts one" on public.conversations
  with check (
    (
      passenger_id = (select auth.uid())
      and exists (select 1 from public.rides r
                  where r.id = conversations.ride_id
                    and r.driver_id is not null
                    and r.driver_id <> (select auth.uid()))
    )
    or
    (
      exists (select 1 from public.rides r
              where r.id = conversations.ride_id
                and r.driver_id = (select auth.uid()))
      and exists (select 1 from public.bookings b
                  where b.ride_id = conversations.ride_id
                    and b.passenger_id = conversations.passenger_id)
    )
  );

alter policy "messages: conversation members send" on public.messages
  with check (
    sender_id = (select auth.uid())
    and exists (select 1
                from public.conversations c
                join public.rides r on r.id = c.ride_id
                where c.id = messages.conversation_id
                  and r.driver_id is not null
                  and (c.passenger_id = (select auth.uid())
                       or r.driver_id = (select auth.uid())))
  );


-- Cascades (no row is deleted here; they apply when an account is deleted).
alter table public.users drop constraint users_id_fkey;
alter table public.users
  add constraint users_id_fkey
  foreign key (id) references auth.users (id) on delete cascade;

alter table public.bookings drop constraint bookings_passenger_id_fkey;
alter table public.bookings
  add constraint bookings_passenger_id_fkey
  foreign key (passenger_id) references public.users (id) on delete cascade;

alter table public.messages drop constraint messages_sender_id_fkey;
alter table public.messages
  add constraint messages_sender_id_fkey
  foreign key (sender_id) references public.users (id) on delete cascade;

-- Rides stay for their passengers' history, without a driver.
alter table public.rides drop constraint rides_driver_id_fkey;
alter table public.rides
  add constraint rides_driver_id_fkey
  foreign key (driver_id) references public.users (id) on delete set null;

-- Seconds since this session's user last signed in, by any method
-- (password today; OTP, magic link or OAuth if ever added), from the JWT's
-- "amr" claim, which keeps the sign-in time across token refreshes. An
-- anonymous session doesn't count. Null when the token says nothing.
create function private.sign_in_age_seconds()
returns bigint
language sql stable
set search_path = ''
as $$
  select extract(epoch from now())::bigint - max((e ->> 'timestamp')::bigint)
  from jsonb_array_elements(coalesce(auth.jwt() -> 'amr', '[]'::jsonb)) e
  where e ->> 'method' <> 'anonymous'
$$;

create function public.delete_my_account()
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_age bigint := private.sign_in_age_seconds();
  b record;
begin
  if v_uid is null then
    raise exception 'not_signed_in' using errcode = '42501';
  end if;
  if v_age is null or v_age > 600 then
    raise exception 'reauth_required' using errcode = 'SS007';
  end if;

  -- As a driver: rides not yet departed are cancelled, with their bookings,
  -- so passengers see why in their history.
  update public.bookings bk
  set status = 'cancelled',
      cancelled_by = 'driver',
      cancel_reason_code = 'account_deleted',
      cancel_reason = null,
      cancelled_at = now()
  from public.rides r
  where r.id = bk.ride_id
    and r.driver_id = v_uid
    and r.status = 'scheduled'
    and r.departure_at > now()
    and bk.status in ('pending', 'accepted');
  update public.rides
  set status = 'cancelled',
      cancel_reason_code = 'account_deleted',
      cancel_reason = null,
      cancelled_at = now(),
      available_seats = seats_total
  where driver_id = v_uid
    and status = 'scheduled'
    and departure_at > now();
  -- What the kept rides said about the driver.
  update public.rides
  set driver_name = '',
      driver_initials = '',
      description = null,
      meeting_point = null
  where driver_id = v_uid;

  -- As a passenger: accepted seats on rides not yet departed go back to
  -- their drivers (the bookings themselves are deleted with the account).
  for b in
    select bk.ride_id, bk.seats
    from public.bookings bk
    join public.rides r on r.id = bk.ride_id
    where bk.passenger_id = v_uid
      and bk.status = 'accepted'
      and r.status = 'scheduled'
      and r.departure_at > now()
  loop
    update public.rides
    set available_seats = least(seats_total, available_seats + b.seats)
    where id = b.ride_id;
  end loop;

  -- Profile, phone, bookings, messages and conversations cascade.
  delete from auth.users where id = v_uid;
end;
$$;

-- ── 7. Data export ───────────────────────────────────────────────────────────
-- Everything stored about the signed-in user. Messages: the ones they wrote
-- (what others wrote to them is the others' data).
create function public.export_my_data()
returns jsonb
language sql stable security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'format', 'sureseat-export-1',
    'exported_at', now(),
    'account', (select jsonb_build_object('id', a.id, 'email', a.email,
                                          'created_at', a.created_at,
                                          'last_sign_in_at', a.last_sign_in_at)
                from auth.users a where a.id = auth.uid()),
    'profile', (select to_jsonb(u) - 'phone_number'
                from public.users u where u.id = auth.uid()),
    'phone', (select to_jsonb(c) from public.user_contacts c
              where c.user_id = auth.uid()),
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
                               from public.messages m where m.sender_id = auth.uid()), '[]')
  )
  where auth.uid() is not null
$$;

-- ── 8. Triggers ──────────────────────────────────────────────────────────────
create trigger rides_client_rules
  before insert or update on public.rides
  for each row execute function private.rides_client_rules();
create trigger rides_rate_limit
  before insert on public.rides
  for each row execute function private.rate_limit();
create trigger bookings_rate_limit
  before insert on public.bookings
  for each row execute function private.rate_limit();
create trigger conversations_rate_limit
  before insert on public.conversations
  for each row execute function private.rate_limit();
create trigger messages_rate_limit
  before insert on public.messages
  for each row execute function private.rate_limit();

-- ── 9. Privileges ───────────────────────────────────────────────────
revoke all on public.users, public.rides, public.bookings, public.messages,
              public.conversations, public.rides_public
  from anon;
revoke truncate, trigger, references, maintain
  on public.users, public.rides, public.bookings, public.messages
  from authenticated;

-- Future objects in public: nothing for anon, functions for nobody by
-- default (every migration grants what it needs).
alter default privileges for role postgres in schema public
  revoke all on tables from anon;
alter default privileges for role postgres in schema public
  revoke all on sequences from anon;
alter default privileges for role postgres in schema public
  revoke execute on functions from public, anon;

revoke all on function
  public.ride_contacts(uuid),
  public.cancel_booking(uuid, text, text),
  public.cancel_ride(uuid, text, text),
  public.delete_my_account(),
  public.export_my_data()
  from public, anon;
grant execute on function
  public.ride_contacts(uuid),
  public.cancel_booking(uuid, text, text),
  public.cancel_ride(uuid, text, text),
  public.delete_my_account(),
  public.export_my_data()
  to authenticated;

revoke all on function
  private.tn_mobile(text),
  private.users_before_write(),
  private.rides_client_rules(),
  private.rate_limit(),
  private.legacy_reason_code(text),
  private.sign_in_age_seconds()
  from public, anon, authenticated;
-- What runs as the signed-in user (triggers and what they call).
grant execute on function
  private.tn_mobile(text),
  private.users_before_write(),
  private.rides_client_rules(),
  private.rate_limit()
  to authenticated;

-- ── 10. messages_legacy ─────────────────────────────────────────────
drop table public.messages_legacy;

commit;

-- Read-only summary of the result.
select (select count(*) from public.user_contacts)                           as phones_private,
       (select count(*) from public.users where phone_number is not null)    as phones_left_public,
       (select count(*) from public.rides where cancel_reason_code is not null)    as rides_with_code,
       (select count(*) from public.bookings where cancel_reason_code is not null) as bookings_with_code,
       (select count(*) from pg_class where relname = 'messages_legacy')     as messages_legacy_left;


-- ─────────────────────────────────────────────────────────────────────────────
-- Verification (read-only, after applying): supabase/queries/08_verify_0006.sql
--
-- Rollback: supabase/queries/09_rollback_0006.sql, one transaction. It puts
-- every number from user_contacts back into users.phone_number (readable by
-- every signed-in user again, as before 0006), drops user_contacts, the new
-- triggers, checks, functions and policies' extra conditions, restores
-- 0005's cancel_ride / cancel_booking (uuid, text) with the reason codes
-- written back as French text, the foreign keys without ON DELETE, and
-- anon's grants. messages_legacy (4 test messages) cannot come back.
-- ─────────────────────────────────────────────────────────────────────────────
