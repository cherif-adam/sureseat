-- ─────────────────────────────────────────────────────────────────────────────
-- SureSeat: 0003 booking cancel status and re-requests.
-- STATUS: APPLIED 2026-11-16 (SQL Editor, approved)
--
-- 1. bookings.status also accepts 'cancelled'.
-- 2. The plain UNIQUE (ride_id, passenger_id) from 0002 becomes a partial
--    unique index on ACTIVE requests only (pending / accepted). A passenger can
--    request the same ride again after being rejected or after cancelling,
--    but never hold two active requests on one ride.
-- 3. A plain index on bookings.ride_id replaces the lookup coverage the old
--    unique index gave (used by the cascade delete from rides).
--
-- Contains 2 DROP CONSTRAINT statements: bookings_status_check is re-added
-- with the extra value; bookings_ride_passenger_key is replaced by the partial
-- unique index. No table, column or row is dropped or deleted.
--
-- Safe with current data: every existing row is pending/accepted/rejected,
-- and 0002's unique key guarantees no duplicate active pairs exist.
--
-- Not included (needed once the app has a "Cancel" button, Phase B):
--   • an UPDATE policy letting the passenger set their own booking to
--     'cancelled' (today only the driver may update, to accepted/rejected);
--   • giving the seat back when an ACCEPTED booking is cancelled.
--
-- Runs as one transaction: if any statement fails, nothing is changed.
-- ─────────────────────────────────────────────────────────────────────────────

begin;

-- ── 1. Allow 'cancelled' ─────────────────────────────────────────────────────
alter table public.bookings drop constraint bookings_status_check;
alter table public.bookings
  add constraint bookings_status_check
  check (status in ('pending', 'accepted', 'rejected', 'cancelled'));

-- ── 2. One ACTIVE request per passenger per ride ─────────────────────────────
alter table public.bookings drop constraint bookings_ride_passenger_key;

create unique index bookings_active_request_key
  on public.bookings (ride_id, passenger_id)
  where status in ('pending', 'accepted');

-- ── 3. Lookups by ride ───────────────────────────────────────────────────────
create index bookings_ride_id_idx on public.bookings (ride_id);

commit;


-- ─────────────────────────────────────────────────────────────────────────────
-- Verification (read-only, run after applying):
--   select conname, pg_get_constraintdef(oid) from pg_constraint
--   where conrelid = 'public.bookings'::regclass order by conname;
--   select indexname, indexdef from pg_indexes
--   where schemaname = 'public' and tablename = 'bookings' order by indexname;
-- Expected: bookings_status_check lists 4 values, bookings_ride_passenger_key
-- is gone, bookings_active_request_key shows "WHERE (status = ANY (...))".
-- ─────────────────────────────────────────────────────────────────────────────
