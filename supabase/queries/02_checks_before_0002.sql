-- SureSeat · query 2: data checks before migration 0002.
-- READ-ONLY, one SELECT statement. Returns counts and object names only, no row data.
-- Checks 1–5 must be 0, otherwise 0002's NOT NULL / CHECK / UNIQUE steps would fail.
select check_name, value
from (
  select 1 as n, 'bookings with ride_id null'::text as check_name,
         count(*)::text as value
  from public.bookings where ride_id is null
  union all
  select 2, 'bookings with passenger_id null', count(*)::text
  from public.bookings where passenger_id is null
  union all
  select 3, 'bookings with status null', count(*)::text
  from public.bookings where status is null
  union all
  select 4, 'bookings with status not pending/accepted/rejected', count(*)::text
  from public.bookings
  where status is not null and status not in ('pending', 'accepted', 'rejected')
  union all
  select 5, 'duplicate (ride_id, passenger_id) pairs', count(*)::text
  from (select ride_id, passenger_id from public.bookings
        group by ride_id, passenger_id having count(*) > 1) d
  union all
  select 6, 'bookings on the passenger''s own ride', count(*)::text
  from public.bookings b join public.rides r on r.id = b.ride_id
  where r.driver_id = b.passenger_id
  union all
  select 7, 'rides with driver_id null', count(*)::text
  from public.rides where driver_id is null
  union all
  select 8, 'rides per available_seats value (seats:rides)',
         coalesce((select string_agg(s.available_seats::text || ':' || s.c::text, ', '
                                     order by s.available_seats)
                   from (select available_seats, count(*) as c
                         from public.rides group by available_seats) s), '-')
  union all
  select 9, 'auth users without a profile row', count(*)::text
  from auth.users u
  where not exists (select 1 from public.users p where p.id = u.id)
  union all
  select 10, 'auth users with full_name in sign-up metadata', count(*)::text
  from auth.users
  where coalesce(raw_user_meta_data ->> 'full_name', '') <> ''
  union all
  select 11, 'auth users with unconfirmed email', count(*)::text
  from auth.users where email_confirmed_at is null
  union all
  select 12, 'profiles with a fallback name (Conducteur/Utilisateur)', count(*)::text
  from public.users where full_name in ('Conducteur', 'Utilisateur')
  union all
  select 13, 'existing triggers on auth.users',
         coalesce((select string_agg(t.tgname::text, ', ')
                   from pg_trigger t
                   where t.tgrelid = 'auth.users'::regclass and not t.tgisinternal), 'none')
  union all
  select 14, 'functions named handle_new_user (any schema)', count(*)::text
  from pg_proc where proname = 'handle_new_user'
  union all
  select 15, 'existing constraints/indexes with the names 0002 uses',
         coalesce((select string_agg(c.relname::text, ', ')
                   from pg_class c
                   where c.relname in ('bookings_ride_passenger_key',
                                       'bookings_passenger_id_idx',
                                       'messages_ride_id_created_at_idx',
                                       'messages_sender_id_idx',
                                       'rides_driver_id_idx')), 'none')
  union all
  select 16, 'is bookings already in supabase_realtime', count(*)::text
  from pg_publication_tables
  where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'bookings'
) q
order by n;
