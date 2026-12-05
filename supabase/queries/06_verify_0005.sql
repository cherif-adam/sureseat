-- SureSeat · query 6: verify migration 0005. READ-ONLY, one SELECT statement.
-- Each row shows the live value next to what 0005 should have produced.
-- Behaviour (locks, seats, refusals) is proven by tool/rls_check.dart.
select n, check_name, value, expected
from (
  select 1 as n, 'rides NOT NULL new columns'::text as check_name,
         coalesce((select string_agg(attname::text, ', ' order by attname) from pg_attribute
                   where attrelid = 'public.rides'::regclass and attnum > 0 and not attisdropped
                     and attnotnull
                     and attname in ('departure_at', 'status', 'seats_total', 'price_tnd')), 'none')
           as value,
         'departure_at, price_tnd, seats_total, status'::text as expected
  union all
  select 2, 'rides new nullable columns',
         (select count(*)::text from pg_attribute
          where attrelid = 'public.rides'::regclass and attnum > 0 and not attisdropped
            and not attnotnull
            and attname in ('est_duration_min', 'origin_id', 'destination_id', 'origin_gov',
                            'destination_gov', 'meeting_point', 'meeting_lat', 'meeting_lng',
                            'has_ac', 'luggage', 'smoking_allowed', 'pets_allowed',
                            'max_two_back', 'cancel_reason', 'cancelled_at')),
         '15'
  union all
  select 3, 'old rides columns still there (old build)',
         (select count(*)::text from pg_attribute
          where attrelid = 'public.rides'::regclass and attnum > 0 and not attisdropped
            and attname in ('driver_name', 'driver_initials', 'departure', 'destination', 'time',
                            'price', 'available_seats', 'driver_rating', 'avatar_color',
                            'is_daily', 'description', 'ride_date')),
         '12'
  union all
  select 4, 'bookings new columns',
         coalesce((select string_agg(attname::text, ', ' order by attname) from pg_attribute
                   where attrelid = 'public.bookings'::regclass and attnum > 0 and not attisdropped
                     and attname in ('seats', 'cancel_reason', 'cancelled_by', 'cancelled_at')),
                  'none'),
         'cancel_reason, cancelled_at, cancelled_by, seats'
  union all
  select 5, 'bookings_status_check',
         coalesce((select pg_get_constraintdef(oid) from pg_constraint
                   where conrelid = 'public.bookings'::regclass and conname = 'bookings_status_check'),
                  'MISSING'),
         'CHECK ((status = ANY (ARRAY[''pending''::text, ''accepted''::text, ''rejected''::text, ''cancelled''::text, ''expired''::text, ''completed''::text])))'
  union all
  select 6, 'rides check constraints added',
         (select count(*)::text from pg_constraint
          where conrelid = 'public.rides'::regclass
            and conname in ('rides_status_check', 'rides_seats_total_check', 'rides_free_seats_check',
                            'rides_price_tnd_check', 'rides_est_duration_check',
                            'rides_meeting_point_check', 'rides_meeting_lat_check',
                            'rides_meeting_lng_check', 'rides_luggage_check',
                            'rides_cancel_reason_check')),
         '10'
  union all
  select 7, 'rides with inconsistent seats (free > total, or free + accepted <> total on scheduled rides)',
         (select count(*)::text from public.rides r
          where r.available_seats > r.seats_total
             or (r.status = 'scheduled'
                 and r.available_seats + (select coalesce(sum(b.seats), 0) from public.bookings b
                                          where b.ride_id = r.id and b.status = 'accepted')
                     <> r.seats_total)),
         '0'
  union all
  select 8, 'departure_at matches ride_date (Tunis day)',
         (select count(*)::text from public.rides
          where (departure_at at time zone 'Africa/Tunis')::date <> ride_date),
         '0'
  union all
  select 9, 'rides without city ids (unknown names, for the record)',
         (select count(*)::text from public.rides where origin_id is null or destination_id is null),
         'pre-check row 9'
  union all
  select 10, 'pending bookings on departed rides',
         (select count(*)::text from public.bookings b join public.rides r on r.id = b.ride_id
          where b.status = 'pending' and r.departure_at <= now()),
         '0'
  union all
  select 11, 'view rides_public: security_invoker; readable by anon / authenticated',
         coalesce((select array_to_string(reloptions, ',') from pg_class
                   where oid = 'public.rides_public'::regclass), 'MISSING')
         || '; ' || has_table_privilege('anon', 'public.rides_public', 'select')::text
         || ' / ' || has_table_privilege('authenticated', 'public.rides_public', 'select')::text,
         'security_invoker=true; false / true'
  union all
  select 12, 'RPCs: security definer, search_path set, executable by anon / authenticated',
         coalesce((select string_agg(p.proname::text || '=' || p.prosecdef::text
                                     || ',' || (p.proconfig is not null)::text
                                     || ',' || has_function_privilege('anon', p.oid, 'execute')::text
                                     || '/' || has_function_privilege('authenticated', p.oid, 'execute')::text,
                                     ' ' order by p.proname)
                   from pg_proc p
                   where p.pronamespace = 'public'::regnamespace
                     and p.proname in ('request_booking', 'accept_booking', 'reject_booking',
                                       'cancel_booking', 'cancel_ride')), 'MISSING'),
         'accept_booking=true,true,false/true cancel_booking=true,true,false/true cancel_ride=true,true,false/true reject_booking=true,true,false/true request_booking=true,true,false/true'
  union all
  select 13, 'schema private: usage by anon / authenticated; run_lifecycle by authenticated',
         has_schema_privilege('anon', 'private', 'usage')::text
         || ' / ' || has_schema_privilege('authenticated', 'private', 'usage')::text
         || '; ' || has_function_privilege('authenticated', 'private.run_lifecycle()', 'execute')::text,
         'false / true; false'
  union all
  select 14, 'guard triggers',
         coalesce((select string_agg(tgrelid::regclass::text || ':' || tgname, ', ' order by tgname)
                   from pg_trigger
                   where tgrelid in ('public.rides'::regclass, 'public.bookings'::regclass)
                     and not tgisinternal), 'none'),
         'public.bookings:bookings_before_update, public.rides:rides_before_write'
  union all
  select 15, 'policies use the private helpers',
         coalesce((select string_agg(policyname::text, ', ' order by policyname) from pg_policies
                   where schemaname = 'public'
                     and (coalesce(qual, '') like '%private.%'
                          or coalesce(with_check, '') like '%private.%')), 'none'),
         'bookings: passenger requests a seat, rides: signed-in users read rides'
  union all
  select 16, 'cron jobs',
         coalesce((select string_agg(jobname || ' ' || schedule || ' active=' || active::text,
                                     ', ' order by jobname)
                   from cron.job where jobname like 'sureseat-%'), 'none'),
         'sureseat-cron-log-purge 17 3 * * * active=true, sureseat-lifecycle */5 * * * * active=true'
  union all
  select 17, 'last lifecycle run (after 5 minutes)',
         coalesce((select d.status || ' at ' || to_char(d.end_time, 'YYYY-MM-DD HH24:MI')
                   from cron.job_run_details d join cron.job j on j.jobid = d.jobid
                   where j.jobname = 'sureseat-lifecycle'
                   order by d.end_time desc nulls last limit 1), 'not run yet'),
         'succeeded at <recent>'
  union all
  select 18, 'statuses (rides; bookings)',
         coalesce((select string_agg(status || '=' || c, ', ' order by status)
                   from (select status, count(*)::text c from public.rides group by status) s), 'none')
         || '; ' ||
         coalesce((select string_agg(status || '=' || c, ', ' order by status)
                   from (select status, count(*)::text c from public.bookings group by status) s), 'none'),
         'for the record'
) q
order by n;
