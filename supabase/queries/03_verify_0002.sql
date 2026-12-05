-- SureSeat · query 3: verify migration 0002. READ-ONLY, one SELECT statement.
-- Each row shows the live value next to what 0002 should have produced.
select check_name, value, expected
from (
  select 1 as n, 'check_seats'::text as check_name,
         coalesce((select pg_get_constraintdef(oid) from pg_constraint
                   where conrelid = 'public.rides'::regclass and conname = 'check_seats'),
                  'MISSING') as value,
         'CHECK (((available_seats >= 0) AND (available_seats <= 8)))'::text as expected
  union all
  select 2, 'bookings_ride_id_fkey',
         coalesce((select pg_get_constraintdef(oid) from pg_constraint
                   where conrelid = 'public.bookings'::regclass and conname = 'bookings_ride_id_fkey'),
                  'MISSING'),
         'FOREIGN KEY (ride_id) REFERENCES rides(id) ON DELETE CASCADE'
  union all
  select 3, 'bookings_status_check',
         coalesce((select pg_get_constraintdef(oid) from pg_constraint
                   where conrelid = 'public.bookings'::regclass and conname = 'bookings_status_check'),
                  'MISSING'),
         'CHECK ((status = ANY (ARRAY[''pending''::text, ''accepted''::text, ''rejected''::text])))'
  union all
  select 4, 'bookings_ride_passenger_key',
         coalesce((select pg_get_constraintdef(oid) from pg_constraint
                   where conrelid = 'public.bookings'::regclass and conname = 'bookings_ride_passenger_key'),
                  'MISSING'),
         'UNIQUE (ride_id, passenger_id)'
  union all
  select 5, 'bookings NOT NULL columns',
         coalesce((select string_agg(attname::text, ', ' order by attnum) from pg_attribute
                   where attrelid = 'public.bookings'::regclass and attnum > 0
                     and not attisdropped and attnotnull), 'none'),
         'id, ride_id, passenger_id, status, created_at'
  union all
  select 6, 'trigger on auth.users',
         coalesce((select string_agg(tgname::text || ' -> ' || tgfoid::regproc::text
                                     || case when tgenabled = 'D' then ' (DISABLED)' else '' end, ', ')
                   from pg_trigger
                   where tgrelid = 'auth.users'::regclass and not tgisinternal), 'none'),
         'on_auth_user_created -> handle_new_user'
  union all
  select 7, 'handle_new_user executable by anon / authenticated',
         coalesce((select has_function_privilege('anon', p.oid, 'execute')::text || ' / '
                          || has_function_privilege('authenticated', p.oid, 'execute')::text
                   from pg_proc p
                   where p.pronamespace = 'public'::regnamespace and p.proname = 'handle_new_user'),
                  'MISSING'),
         'false / false'
  union all
  select 8, 'booking request policy requires a free seat',
         coalesce((select (with_check like '%available_seats > 0%')::text from pg_policies
                   where schemaname = 'public' and tablename = 'bookings'
                     and policyname = 'bookings: passenger requests a seat'), 'MISSING'),
         'true'
  union all
  select 9, 'new indexes',
         coalesce((select string_agg(indexname::text, ', ' order by indexname) from pg_indexes
                   where schemaname = 'public'
                     and indexname in ('bookings_passenger_id_idx', 'messages_ride_id_created_at_idx',
                                       'messages_sender_id_idx', 'rides_driver_id_idx')), 'none'),
         'bookings_passenger_id_idx, messages_ride_id_created_at_idx, messages_sender_id_idx, rides_driver_id_idx'
  union all
  select 10, 'realtime tables',
         coalesce((select string_agg(tablename::text, ', ' order by tablename) from pg_publication_tables
                   where pubname = 'supabase_realtime'), 'none'),
         'bookings, messages'
  union all
  select 11, 'RLS enabled',
         coalesce((select string_agg(relname::text || '=' || relrowsecurity::text, ', ' order by relname)
                   from pg_class
                   where relnamespace = 'public'::regnamespace and relkind = 'r'), 'none'),
         'bookings=true, messages=true, rides=true, users=true'
) q
order by n;
