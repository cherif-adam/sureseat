-- ─────────────────────────────────────────────────────────────────────────────
-- SureSeat: 0002 integrity and profiles.   STATUS: APPLIED 2026-11-16 (SQL Editor, approved)
--   Query 2, run afterwards, shows the trigger, the function, the 4 indexes,
--   the unique key and bookings in realtime. Single transaction, so all
--   statements are in.
--
-- Prerequisites:
--   • 0001_enable_rls.sql applied (done 2026-11-16).
--   • supabase/queries/02_checks_before_0002.sql returns 0 for checks 1–5.
--   • Ships together with the app change in lib/services/auth_service.dart
--     (signUp no longer inserts the profile row; the trigger below does).
--
-- Fixes: the last seat, ride deletion, the profile trigger, live booking
-- updates, booking constraints and missing indexes (sections 1 to 6).
--
-- Contains 2 DROP CONSTRAINT statements: each one removes a constraint and
-- immediately re-adds it in its corrected form, in the same transaction.
-- No table, column or row is dropped or deleted.
--
-- Runs as one transaction: if any statement fails, nothing is changed.
-- ─────────────────────────────────────────────────────────────────────────────

begin;

-- ── 1. Profile row created at sign-up ───────────────────────────────────
-- Name comes from the 'full_name' metadata the app passes to signUp; falls
-- back to the part of the email before '@'.
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.users (id, full_name)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
             split_part(new.email, '@', 1))
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

-- Only the trigger needs it; default privileges would expose it to anon.
revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Backfill: profile rows for any existing account that lacks one
-- (query 2, check 9; expected 0, in which case this inserts nothing).
insert into public.users (id, full_name)
select u.id,
       coalesce(nullif(trim(u.raw_user_meta_data ->> 'full_name'), ''),
                split_part(u.email, '@', 1))
from auth.users u
where not exists (select 1 from public.users p where p.id = u.id)
on conflict (id) do nothing;

-- ── 2. Seats may reach 0 when the last seat is accepted ─────────────────
alter table public.rides drop constraint check_seats;
alter table public.rides
  add constraint check_seats check (available_seats between 0 and 8);

-- Seats can now be 0, so a request must target a ride with a free seat.
-- (Same policy as in 0001, plus the available_seats > 0 condition.)
alter policy "bookings: passenger requests a seat" on public.bookings
  with check (
    passenger_id = (select auth.uid())
    and status = 'pending'
    and exists (select 1 from public.rides r
                where r.id = bookings.ride_id
                  and r.driver_id is distinct from (select auth.uid())
                  and r.available_seats > 0)
  );

-- ── 3. Deleting a ride deletes its bookings ─────────────────────────────
-- (Messages already cascade.) The cascade runs inside the database, so the
-- driver deleting their own ride also removes its bookings despite RLS.
alter table public.bookings drop constraint bookings_ride_id_fkey;
alter table public.bookings
  add constraint bookings_ride_id_fkey
  foreign key (ride_id) references public.rides (id) on delete cascade;

-- ── 4. Booking constraints ──────────────────────────────────────────────
alter table public.bookings alter column ride_id      set not null;
alter table public.bookings alter column passenger_id set not null;
alter table public.bookings alter column status       set not null;

alter table public.bookings
  add constraint bookings_status_check
  check (status in ('pending', 'accepted', 'rejected'));

-- One request per passenger per ride. Its index also serves lookups by ride_id.
alter table public.bookings
  add constraint bookings_ride_passenger_key unique (ride_id, passenger_id);

-- ── 5. Indexes on foreign keys ──────────────────────────────────────────
create index bookings_passenger_id_idx       on public.bookings (passenger_id);
create index messages_ride_id_created_at_idx on public.messages (ride_id, created_at);
create index messages_sender_id_idx          on public.messages (sender_id);
create index rides_driver_id_idx             on public.rides (driver_id);

-- ── 6. Live updates for the driver's booking requests ───────────────────
-- Realtime applies the bookings SELECT policy from 0001, so each user only
-- receives changes on bookings they are allowed to see.
alter publication supabase_realtime add table public.bookings;

commit;


-- ─────────────────────────────────────────────────────────────────────────────
-- Verification (read-only, run after applying):
--   select tgname from pg_trigger where tgrelid = 'auth.users'::regclass and not tgisinternal;
--   select conname, pg_get_constraintdef(oid) from pg_constraint
--   where conrelid in ('public.rides'::regclass, 'public.bookings'::regclass) order by conname;
--   select indexname from pg_indexes where schemaname = 'public' order by indexname;
--   select tablename from pg_publication_tables where pubname = 'supabase_realtime';
-- ─────────────────────────────────────────────────────────────────────────────
