-- ─────────────────────────────────────────────────────────────────────────────
-- SureSeat: 0001 enable RLS.   STATUS: APPLIED 2026-11-16 (SQL Editor, approved)
--   Verified the same day: logged-out REST requests return 0 rows on all 4
--   tables, and calling rls_auto_enable as anon is refused (42501).
--
-- Fixes the Security Advisor findings:
--   • rls_disabled_in_public on users, rides, bookings, messages (critical)
--   • SECURITY DEFINER function public.rls_auto_enable() executable by anon /
--     authenticated
--
-- Policies follow what the current app does (lib/services/*.dart):
--   • Logged-out (anon) clients get NO access to any row.
--   • Every screen works only when signed in ("authenticated").
--   • Writes are limited to your own rows; drivers answer bookings on their
--     own rides only.
--   • Chat: the app has one shared thread per ride, opened from any ride card
--     (even before booking), so signed-in users can read every ride's
--     messages. Tighten this when the chat becomes private per booking.
--
-- Runs as one transaction: if any statement fails, nothing is changed.
-- Rollback (if ever needed): see the end of this file.
-- ─────────────────────────────────────────────────────────────────────────────

begin;

-- ── 1. Turn RLS on (no policy = no access; policies below open what's needed)
alter table public.users    enable row level security;
alter table public.rides    enable row level security;
alter table public.bookings enable row level security;
alter table public.messages enable row level security;

-- ── 2. users ─────────────────────────────────────────────────────────────────
-- Drivers and passengers see each other's names (booking requests, chat).
create policy "users: signed-in users read profiles"
  on public.users for select to authenticated
  using (true);

-- The app inserts its own profile row after sign-up (and as a fallback).
create policy "users: insert own profile"
  on public.users for insert to authenticated
  with check (id = (select auth.uid()));

create policy "users: update own profile"
  on public.users for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- ── 3. rides ─────────────────────────────────────────────────────────────────
create policy "rides: signed-in users read rides"
  on public.rides for select to authenticated
  using (true);

create policy "rides: publish as yourself"
  on public.rides for insert to authenticated
  with check (driver_id = (select auth.uid()));

-- Driver only. The app decrements available_seats when the driver accepts.
create policy "rides: driver updates own ride"
  on public.rides for update to authenticated
  using (driver_id = (select auth.uid()))
  with check (driver_id = (select auth.uid()));

create policy "rides: driver deletes own ride"
  on public.rides for delete to authenticated
  using (driver_id = (select auth.uid()));

-- ── 4. bookings ──────────────────────────────────────────────────────────────
-- Visible to the passenger who asked and to the driver of the ride.
create policy "bookings: passenger or driver reads"
  on public.bookings for select to authenticated
  using (
    passenger_id = (select auth.uid())
    or exists (select 1 from public.rides r
               where r.id = bookings.ride_id
                 and r.driver_id = (select auth.uid()))
  );

-- A passenger requests a seat on someone else's ride, always as 'pending'.
create policy "bookings: passenger requests a seat"
  on public.bookings for insert to authenticated
  with check (
    passenger_id = (select auth.uid())
    and status = 'pending'
    and exists (select 1 from public.rides r
                where r.id = bookings.ride_id
                  and r.driver_id is distinct from (select auth.uid()))
  );

-- Only the ride's driver accepts or refuses.
create policy "bookings: driver accepts or refuses"
  on public.bookings for update to authenticated
  using (
    exists (select 1 from public.rides r
            where r.id = bookings.ride_id
              and r.driver_id = (select auth.uid()))
  )
  with check (
    status in ('accepted', 'rejected')
    and exists (select 1 from public.rides r
                where r.id = bookings.ride_id
                  and r.driver_id = (select auth.uid()))
  );

-- ── 5. messages ──────────────────────────────────────────────────────────────
-- Realtime applies these SELECT rules too, so anon stops receiving live chat.
create policy "messages: signed-in users read ride threads"
  on public.messages for select to authenticated
  using (true);

create policy "messages: send as yourself"
  on public.messages for insert to authenticated
  with check (sender_id = (select auth.uid()));

-- (No UPDATE or DELETE policies anywhere: the app never edits or deletes
--  bookings, messages or profiles, so nobody can.)

-- ── 6. Event-trigger helper: nobody needs to call it directly ───────────────
-- The ensure_rls event trigger keeps working: Postgres does not check EXECUTE
-- when it fires an event trigger, and the owner (postgres) keeps the right.
revoke execute on function public.rls_auto_enable() from public, anon, authenticated;

commit;


-- ─────────────────────────────────────────────────────────────────────────────
-- Verification (read-only, run after applying):
--   select relname, relrowsecurity from pg_class
--   where relnamespace = 'public'::regnamespace and relkind = 'r';
--   select tablename, policyname, cmd, roles from pg_policies
--   where schemaname = 'public' order by tablename, policyname;
--   select has_function_privilege('anon', 'public.rls_auto_enable()', 'execute');
--
-- Rollback (restores today's open state; do not use unless something breaks):
--   alter table public.users    disable row level security;
--   alter table public.rides    disable row level security;
--   alter table public.bookings disable row level security;
--   alter table public.messages disable row level security;
--   (the policies can stay; they have no effect while RLS is disabled)
-- ─────────────────────────────────────────────────────────────────────────────
