-- SureSeat · query 5: checks before migration 0005 (ride lifecycle).
-- READ-ONLY, one SELECT statement. Counts, object names and the distinct
-- time/price/city TEXT values that 0005 cannot read (format strings, no
-- personal data).
--
-- Must be as expected before running 0005:
--   1        pg_cron is available (installed_version may be empty: 0005 installs it)
--   2        Africa/Tunis is a known time zone
--   3–6      0: nothing named like 0005's new objects exists yet
--   7        0: every price can be read as a number (else 0005 aborts)
--   8        0 is best: these rides get 12:00 as departure time
--   9        0 is best: these rides get no city ids (nullable for now)
--  10        0: seats + accepted bookings fit in 8
--  11        only pending / accepted / rejected / cancelled
--  12        0: rides without a driver
-- Rows 13–15 are for the record.
select n, check_name, value, expected
from (
  select 1 as n, 'pg_cron available (default / installed)'::text as check_name,
         coalesce((select default_version || ' / ' || coalesce(installed_version, 'not installed')
                   from pg_available_extensions where name = 'pg_cron'), 'NOT AVAILABLE') as value,
         'a version / not installed (or installed)'::text as expected
  union all
  select 2, 'time zone Africa/Tunis known',
         (select count(*)::text from pg_timezone_names where name = 'Africa/Tunis'), '1'
  union all
  select 3, 'rides columns 0005 adds that already exist',
         coalesce((select string_agg(attname::text, ', ') from pg_attribute
                   where attrelid = 'public.rides'::regclass and attnum > 0 and not attisdropped
                     and attname in ('departure_at', 'est_duration_min', 'status', 'seats_total',
                                     'price_tnd', 'origin_id', 'destination_id', 'origin_gov',
                                     'destination_gov', 'meeting_point', 'meeting_lat', 'meeting_lng',
                                     'has_ac', 'luggage', 'smoking_allowed', 'pets_allowed',
                                     'max_two_back', 'cancel_reason', 'cancelled_at')), '0'),
         '0'
  union all
  select 4, 'bookings columns 0005 adds that already exist',
         coalesce((select string_agg(attname::text, ', ') from pg_attribute
                   where attrelid = 'public.bookings'::regclass and attnum > 0 and not attisdropped
                     and attname in ('seats', 'cancel_reason', 'cancelled_by', 'cancelled_at')), '0'),
         '0'
  union all
  select 5, 'schema private / view rides_public already there',
         (select count(*)::text from pg_namespace where nspname = 'private')
         || ' / ' ||
         (select count(*)::text from pg_class
          where relnamespace = 'public'::regnamespace and relname = 'rides_public'),
         '0 / 0'
  union all
  select 6, 'public functions 0005 adds that already exist',
         coalesce((select string_agg(proname::text, ', ') from pg_proc
                   where pronamespace = 'public'::regnamespace
                     and proname in ('request_booking', 'accept_booking', 'reject_booking',
                                     'cancel_booking', 'cancel_ride')), '0'),
         '0'
  union all
  select 7, 'rides whose price has no number (distinct values)',
         (select count(*)::text || coalesce(': ' || string_agg(distinct price, ' | '), '')
          from public.rides
          where regexp_match(translate(price, '٠١٢٣٤٥٦٧٨٩', '0123456789'), '\d') is null),
         '0'
  union all
  select 8, 'rides whose time cannot be read (distinct values)',
         (select count(*)::text || coalesce(': ' || string_agg(distinct "time", ' | '), '')
          from public.rides
          where regexp_match(translate("time", '٠١٢٣٤٥٦٧٨٩', '0123456789'),
                             '(\d{1,2})\s*[:hH.]\s*(\d{2})') is null),
         '0'
  union all
  select 9, 'city names outside the 24 governorates (distinct values)',
         (select count(*)::text || coalesce(': ' || string_agg(distinct c, ' | '), '')
          from (select departure as c from public.rides
                union all select destination from public.rides) x
          where lower(translate(btrim(c), 'éèêëàâäîïôöûüçÉÈÊ', 'eeeeaaaiioouuceee')) not in (
            'ariana', 'ben arous', 'bizerte', 'beja', 'gabes', 'gafsa', 'jendouba', 'kairouan',
            'kasserine', 'kebili', 'la manouba', 'manouba', 'le kef', 'el kef', 'kef', 'mahdia',
            'monastir', 'medenine', 'nabeul', 'sfax', 'sidi bouzid', 'siliana', 'sousse',
            'tataouine', 'tozeur', 'tunis', 'zaghouan')),
         '0'
  union all
  select 10, 'rides where free seats + accepted bookings > 8',
         (select count(*)::text from public.rides r
          where r.available_seats + (select count(*) from public.bookings b
                                     where b.ride_id = r.id and b.status = 'accepted') > 8),
         '0'
  union all
  select 11, 'booking statuses in use',
         coalesce((select string_agg(status || '=' || cnt, ', ' order by status)
                   from (select status, count(*)::text as cnt from public.bookings group by status) s),
                  'none'),
         'subset of pending, accepted, rejected, cancelled'
  union all
  select 12, 'rides with driver_id null',
         (select count(*)::text from public.rides where driver_id is null), '0'
  union all
  select 13, 'rides / bookings',
         (select count(*)::text from public.rides) || ' / ' || (select count(*)::text from public.bookings),
         'for the record'
  union all
  select 14, 'rides whose date is before today (will be completed)',
         (select count(*)::text from public.rides where ride_date < current_date),
         'for the record'
  union all
  select 15, 'pending bookings on rides before today (will expire)',
         (select count(*)::text from public.bookings b join public.rides r on r.id = b.ride_id
          where b.status = 'pending' and r.ride_date < current_date),
         'for the record'
  union all
  select 16, 'owner of rides / bookings; postgres bypasses RLS',
         (select string_agg(relname::text || '=' || pg_get_userbyid(relowner), ', ' order by relname)
          from pg_class where oid in ('public.rides'::regclass, 'public.bookings'::regclass))
         || '; ' || (select rolbypassrls::text from pg_roles where rolname = 'postgres'),
         'owner postgres, or bypass true (the RPCs run as postgres)'
) q
order by n;
