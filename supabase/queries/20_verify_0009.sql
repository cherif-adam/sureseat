-- SureSeat · query 20: verify migration 0009 (demo mode). READ-ONLY, one
-- SELECT statement. Each row shows the live value next to the expected one.
--   Version 2 (2026-11-24, after Adam's review).
-- Behaviour is proven by tool/rls_check.dart, section "Demo (0009)".
--
-- Rows 1–10: the migration itself. Rows 11–14: every read path again
-- (same inventory as query 19, now with request_booking's and
-- ride_bookable's world rule). Row 15: the two avatars policies, "2 of 2"
-- only after Adam updated them in the dashboard
-- (docs/setup/avatars-storage.md, point 4); "0 of 2" before.
-- Rows 16–17 (after query 21): the demo data, and what a real session
-- could see of it if the policies were not there.
select n, check_name, value, expected
from (
  select 1 as n, 'restrictive same-world policies (users, rides)'::text as check_name,
         coalesce((select string_agg(tablename || ':' || permissive || ':' || array_to_string(roles, '+'),
                                     ', ' order by tablename)
                   from pg_policies where policyname like '%same world (demo)'), 'none') as value,
         'rides:RESTRICTIVE:authenticated, users:RESTRICTIVE:authenticated'::text as expected
  union all
  select 2, 'fence triggers (c_refuse_other_world)',
         coalesce((select string_agg(c.relname, ', ' order by c.relname)
                   from pg_trigger t join pg_class c on c.oid = t.tgrelid
                   where t.tgname = 'c_refuse_other_world'), 'none'),
         'blocks, bookings, conversations, messages, reports'
  union all
  select 3, 'demo account guards (auth.users / public.users)',
         (select count(*)::text from pg_trigger
          where tgname = 'sureseat_keep_demo_login' and tgrelid = 'auth.users'::regclass)
         || ' / ' ||
         (select count(*)::text from pg_trigger
          where tgname = 'users_keep_demo' and tgrelid = 'public.users'::regclass),
         '1 / 1'
  union all
  select 4, 'request_booking / ride_bookable check the world',
         (select (prosrc like '%private.is_demo(v_ride.driver_id)%')::text from pg_proc
          where oid = to_regprocedure('public.request_booking(uuid, integer)'))
         || ' / ' ||
         (select (prosrc like '%private.is_demo(r.driver_id)%')::text from pg_proc
          where oid = to_regprocedure('private.ride_bookable(uuid, integer)')),
         'true / true'
  union all
  select 5, '0009 functions callable by authenticated',
         coalesce((select string_agg(p.oid::regprocedure::text, ', '
                                     order by p.oid::regprocedure::text)
                   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                   where ((n.nspname = 'private' and p.proname in
                           ('is_demo', 'keep_demo_login', 'keep_demo_account',
                            'demo_clear', 'demo_ride', 'reset_demo'))
                          or (n.nspname = 'public' and p.proname = 'test_join_demo'))
                     and has_function_privilege('authenticated', p.oid, 'EXECUTE')), 'none'),
         'private.is_demo(uuid), test_join_demo()'
  union all
  select 6, '0009 functions callable by anon',
         (select count(*)::text
          from pg_proc p join pg_namespace n on n.oid = p.pronamespace
          where ((n.nspname = 'private' and p.proname in
                  ('is_demo', 'keep_demo_login', 'keep_demo_account', 'demo_clear',
                   'demo_ride', 'reset_demo'))
                 or (n.nspname = 'public' and p.proname = 'test_join_demo'))
            and has_function_privilege('anon', p.oid, 'EXECUTE')),
         '0'
  union all
  select 7, 'private.demo_users readable by authenticated / anon',
         has_table_privilege('authenticated', 'private.demo_users', 'SELECT')::text
         || ' / ' || has_table_privilege('anon', 'private.demo_users', 'SELECT')::text,
         'false / false'
  union all
  select 8, 'nightly job',
         coalesce((select schedule || ' ' || command || ' active=' || active::text
                   from cron.job where jobname = 'sureseat-demo-reset'), 'missing'),
         '0 2 * * * select private.reset_demo() active=true'
  union all
  select 9, 'security definer + empty search_path (0009 functions)',
         (select count(*)::text
          from pg_proc p join pg_namespace n on n.oid = p.pronamespace
          where ((n.nspname = 'private' and p.proname in
                  ('is_demo', 'keep_demo_login', 'keep_demo_account', 'demo_clear',
                   'demo_ride', 'reset_demo', 'ride_bookable'))
                 or (n.nspname = 'public' and p.proname in ('test_join_demo', 'request_booking')))
            and p.prosecdef
            and coalesce(array_to_string(p.proconfig, ','), '') like '%search_path=""%')
         || ' of 9',
         '9 of 9'
  union all
  select 10, 'refuse_other_world: invoker, empty search_path',
         (select (not prosecdef)::text || ' / ' ||
                 (coalesce(array_to_string(proconfig, ','), '') like '%search_path=""%')::text
          from pg_proc where oid = to_regprocedure('private.refuse_other_world()')),
         'true / true'
  union all
  select 11, 'views in public (security_invoker)',
         coalesce((select string_agg(c.relname || ':' ||
                     case when coalesce(c.reloptions, '{}') @> array['security_invoker=true']
                            or coalesce(c.reloptions, '{}') @> array['security_invoker=on']
                          then 'invoker' else 'DEFINER' end, ', ' order by c.relname)
                   from pg_class c
                   where c.relnamespace = 'public'::regnamespace and c.relkind in ('v', 'm')),
                  'none'),
         'rides_public:invoker'
  union all
  select 12, 'SECURITY DEFINER functions in public callable by authenticated',
         coalesce((select string_agg(p.oid::regprocedure::text, ', '
                                     order by p.oid::regprocedure::text)
                   from pg_proc p
                   where p.pronamespace = 'public'::regnamespace
                     and p.prosecdef
                     and p.prorettype <> 'trigger'::regtype
                     and has_function_privilege('authenticated', p.oid, 'EXECUTE')),
                  'none'),
         'accept_booking(uuid), cancel_booking(uuid,text,text), cancel_ride(uuid,text,text), '
         'delete_my_account(), export_my_data(), reject_booking(uuid), '
         'request_booking(uuid,integer), ride_contacts(uuid), ride_driver_plate(uuid), '
         'test_ban_me(), test_delete_my_reports(), test_join_demo()'
  union all
  select 13, 'anon: functions / tables and views it can use in public',
         coalesce((select string_agg(p.oid::regprocedure::text, ', ')
                   from pg_proc p
                   where p.pronamespace = 'public'::regnamespace
                     and p.prorettype <> 'trigger'::regtype
                     and has_function_privilege('anon', p.oid, 'EXECUTE')), 'none')
         || ' / ' ||
         coalesce((select string_agg(c.relname, ', ' order by c.relname)
                   from pg_class c
                   where c.relnamespace = 'public'::regnamespace
                     and c.relkind in ('r', 'v', 'm', 'p', 'f')
                     and has_table_privilege('anon', c.oid,
                                             'SELECT, INSERT, UPDATE, DELETE')), 'none'),
         'none / none'
  union all
  select 14, 'policies on public tables for anon or every role',
         coalesce((select string_agg(tablename || ': ' || policyname, ', '
                                     order by tablename, policyname)
                   from pg_policies
                   where schemaname = 'public'
                     and (roles && array['anon', 'public']::name[])),
                  'none'),
         'none'
  union all
  select 15, 'avatars INSERT check / UPDATE check refuse demo accounts',
         (select count(*)::text from pg_policies
          where schemaname = 'storage' and tablename = 'objects'
            and ((policyname like 'avatars: owner uploads to own folder%' and cmd = 'INSERT')
                 or (policyname like 'avatars: owner replaces own files%' and cmd = 'UPDATE'))
            and with_check ilike '%not private.is_demo(%')
         || ' of 2',
         '2 of 2 (after the dashboard step)'
  union all
  select 16, 'demo data (after query 21): accounts / rides in the future / bookings / threads',
         (select count(*)::text from private.demo_users where role <> 'test')
         || ' / ' ||
         (select count(*)::text from public.rides
          where driver_id in (select user_id from private.demo_users)
            and departure_at > now())
         || ' / ' ||
         (select count(*)::text from public.bookings
          where passenger_id in (select user_id from private.demo_users))
         || ' / ' ||
         (select count(*)::text from public.conversations
          where passenger_id in (select user_id from private.demo_users)),
         '8 / 20 / 9 / 3'
  union all
  select 17, 'rows joining a demo and a real account (bookings, threads, blocks, reports)',
         ((select count(*) from public.bookings b join public.rides r on r.id = b.ride_id
           where private.is_demo(b.passenger_id) <> private.is_demo(r.driver_id))
          + (select count(*) from public.conversations c join public.rides r on r.id = c.ride_id
             where private.is_demo(c.passenger_id) <> private.is_demo(r.driver_id))
          + (select count(*) from public.blocks k
             where private.is_demo(k.blocker_id) <> private.is_demo(k.blocked_id))
          + (select count(*) from public.reports p
             where p.reported_user_id is not null
               and private.is_demo(p.reporter_id) <> private.is_demo(p.reported_user_id)))::text,
         '0'
) checks
order by n;
