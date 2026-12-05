-- SureSeat · query 9: ROLLBACK of migration 0006. WRITES.
-- Run it only if 0006 breaks something and I (Claude) or you decide to undo
-- it. One transaction: if a statement fails, nothing changes.
--
-- What it does, in order:
--   1. Drops 0006's triggers (limits, publishing rules, phone redirect).
--   2. Puts every phone number from user_contacts back into
--      users.phone_number, then drops user_contacts and ride_contacts().
--      The numbers become readable by every signed-in user again, exactly
--      as before 0006.
--   3. Drops the new length checks.
--   4. Writes reason codes back as French text in cancel_reason (what the
--      app before 0006 shows), drops the code columns from rides_public's
--      source by re-creating the view as in 0005, then drops the columns.
--   5. Drops delete_my_account(), export_my_data() and the new
--      cancel_ride / cancel_booking, and re-creates 0005's (uuid, text)
--      versions, copied verbatim from 0005_ride_lifecycle.sql §8.
--   6. Restores the 0005 rules: ride_bookable, the booking insert policy,
--      the conversation and message insert policies of 0004.
--   7. Foreign keys back to no ON DELETE action. Rides whose driver deleted
--      their account keep driver_id null (allowed before 0006 too).
--   8. anon's grants and the default privileges back as before 0006.
-- messages_legacy (4 test messages) cannot come back.
--
-- After it: the current app needs 0006, so roll back the app too.

begin;

-- 1. Triggers
drop trigger rides_client_rules on public.rides;
drop trigger rides_rate_limit on public.rides;
drop trigger bookings_rate_limit on public.bookings;
drop trigger conversations_rate_limit on public.conversations;
drop trigger messages_rate_limit on public.messages;
drop trigger users_before_write on public.users;

-- 2. Phone numbers back in users (public again, as before 0006)
alter table public.users drop constraint users_phone_number_empty_check;
update public.users u
set phone_number = c.phone
from public.user_contacts c
where c.user_id = u.id;
drop function public.ride_contacts(uuid);
drop table public.user_contacts;

-- 3. Length checks
alter table public.users
  drop constraint users_full_name_check,
  drop constraint users_avatar_url_check;
alter table public.messages drop constraint messages_content_check;
alter table public.rides
  drop constraint rides_description_check,
  drop constraint rides_old_text_check;

-- 4. Reason codes back to text
update public.rides
set cancel_reason = left(case cancel_reason_code
      when 'schedule_change' then 'Changement de programme'
      when 'car_breakdown' then 'Voiture en panne'
      when 'other_transport' then 'J''ai trouvé un autre moyen'
      when 'account_deleted' then 'Compte supprimé'
      else 'Autre raison' end
      || coalesce(' — ' || cancel_reason, ''), 300)   -- the column's limit
where cancel_reason_code is not null;
update public.bookings
set cancel_reason = left(case cancel_reason_code
      when 'schedule_change' then 'Changement de programme'
      when 'car_breakdown' then 'Voiture en panne'
      when 'other_transport' then 'J''ai trouvé un autre moyen'
      when 'account_deleted' then 'Compte supprimé'
      else 'Autre raison' end
      || coalesce(' — ' || cancel_reason, ''), 300)   -- the column's limit
where cancel_reason_code is not null;

-- rides_public without the code column (as created by 0005).
drop view public.rides_public;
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

-- 6 (first, before the column goes). Booking insert policy as in 0005.
alter policy "bookings: passenger requests a seat" on public.bookings
  with check (
    passenger_id = (select auth.uid())
    and status = 'pending'
    and cancel_reason is null
    and cancelled_by is null
    and cancelled_at is null
    and private.ride_bookable(ride_id, seats)
  );

alter table public.rides drop column cancel_reason_code;
alter table public.bookings drop column cancel_reason_code;

-- 5. Functions
drop function public.delete_my_account();
drop function public.export_my_data();
drop function public.cancel_booking(uuid, text, text);
drop function public.cancel_ride(uuid, text, text);
drop function private.sign_in_age_seconds();
drop function private.rides_client_rules();
drop function private.rate_limit();
drop function private.users_before_write();
drop function private.tn_mobile(text);
drop function private.legacy_reason_code(text);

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

revoke all on function
  public.cancel_booking(uuid, text),
  public.cancel_ride(uuid, text)
  from public, anon;
grant execute on function
  public.cancel_booking(uuid, text),
  public.cancel_ride(uuid, text)
  to authenticated;

-- 6. Rules as in 0005 / 0004
create or replace function private.ride_bookable(p_ride_id uuid, p_seats integer)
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

alter policy "conversations: passenger or driver starts one" on public.conversations
  with check (
    (
      passenger_id = (select auth.uid())
      and exists (select 1 from public.rides r
                  where r.id = conversations.ride_id
                    and r.driver_id is distinct from (select auth.uid()))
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
                  and (c.passenger_id = (select auth.uid())
                       or r.driver_id = (select auth.uid())))
  );

drop index public.rides_driver_created_idx;
drop index public.bookings_passenger_created_idx;
drop index public.messages_sender_created_idx;

-- 7. Foreign keys without ON DELETE (as before 0006)
alter table public.users drop constraint users_id_fkey;
alter table public.users
  add constraint users_id_fkey foreign key (id) references auth.users (id);
alter table public.bookings drop constraint bookings_passenger_id_fkey;
alter table public.bookings
  add constraint bookings_passenger_id_fkey
  foreign key (passenger_id) references public.users (id);
alter table public.messages drop constraint messages_sender_id_fkey;
alter table public.messages
  add constraint messages_sender_id_fkey
  foreign key (sender_id) references public.users (id);
alter table public.rides drop constraint rides_driver_id_fkey;
alter table public.rides
  add constraint rides_driver_id_fkey
  foreign key (driver_id) references public.users (id);

-- 8. Grants as before 0006 (the baseline's; RLS still hides every row
--    from anon, which has no policy)
grant delete, insert, maintain, references, select, trigger, truncate, update
  on public.users, public.rides, public.bookings, public.messages
  to anon, authenticated;
alter default privileges for role postgres in schema public
  grant all on tables to anon;
alter default privileges for role postgres in schema public
  grant all on sequences to anon;
alter default privileges for role postgres in schema public
  grant execute on functions to public, anon;

commit;

-- Read-only result: phones back in users, objects gone.
select (select count(*) from public.users where phone_number is not null)  as phones_in_users,
       to_regclass('public.user_contacts')                                 as user_contacts,
       to_regprocedure('public.cancel_ride(uuid, text)')                   as cancel_ride_0005,
       to_regprocedure('public.delete_my_account()')                       as delete_my_account;
