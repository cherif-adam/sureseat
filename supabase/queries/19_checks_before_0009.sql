-- SureSeat · query 19: checks before migration 0009 (demo mode). READ-ONLY,
-- one SELECT statement. Counts, privileges and object names only.
--   Version 2 (2026-11-24, after Adam's review).
--
-- Must be as expected before running 0009 (if a row differs, stop and send
-- Claude the table):
--   1   1 / 1: 0008 is applied (test_ban_me, private.is_test_account)
--   2   none: nothing named like 0009's objects exists yet
--   3–5 true: the SQL Editor's role may add a trigger to auth.users, clear
--       an Auth ban (UPDATE auth.users) and remove MFA factors (DELETE
--       auth.mfa_factors): what the demo guard and the nightly reset need
--   6   pg_cron enabled and running: the extension is installed, the
--       lifecycle job is active, and it ran in the last 15 minutes
--   Read paths (the inventory 0009's header reasons about; nothing else
--   may exist):
--   7   views in public: only rides_public, security_invoker on
--   8   SECURITY DEFINER functions in public that a signed-in user can call
--   9   functions in public that a signed-out client (anon) can call: none
--  10   grants to anon on tables and views in public: none
--  11   row-level policies that apply to anon or to every role: none
-- Row 12 is for the record:
--  12   demo accounts signed up (8: tool/create_demo_accounts.dart ran on
--       2026-11-24)
select n, check_name, value, expected
from (
  select 1 as n, '0008 applied: test_ban_me() / private.is_test_account()'::text as check_name,
         (select count(*)::text from pg_proc
          where oid = to_regprocedure('public.test_ban_me()'))
         || ' / ' ||
         (select count(*)::text from pg_proc
          where oid = to_regprocedure('private.is_test_account()')) as value,
         '1 / 1'::text as expected
  union all
  select 2, '0009 objects that already exist',
         coalesce((select string_agg(x, ', ' order by x) from (
                     select n.nspname || '.' || p.proname as x
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                     where (n.nspname = 'public' and p.proname = 'test_join_demo')
                        or (n.nspname = 'private' and p.proname in
                            ('is_demo', 'refuse_other_world', 'keep_demo_login',
                             'keep_demo_account', 'demo_clear', 'demo_ride', 'reset_demo'))
                     union all
                     select 'private.demo_users' where to_regclass('private.demo_users') is not null
                     union all
                     select 'policy ' || policyname from pg_policies
                     where policyname like '%same world (demo)'
                     union all
                     select 'trigger ' || tgname from pg_trigger
                     where tgname in ('c_refuse_other_world', 'users_keep_demo',
                                      'sureseat_keep_demo_login')
                     union all
                     select 'cron ' || jobname from cron.job where jobname = 'sureseat-demo-reset'
                   ) o), 'none'),
         'none'
  union all
  select 3, 'may add a trigger to auth.users',
         has_table_privilege(current_user, 'auth.users', 'TRIGGER')::text,
         'true'
  union all
  select 4, 'may clear an Auth ban (UPDATE auth.users)',
         has_table_privilege(current_user, 'auth.users', 'UPDATE')::text,
         'true'
  union all
  select 5, 'may remove MFA factors (DELETE auth.mfa_factors)',
         coalesce(has_table_privilege(current_user, 'auth.mfa_factors', 'DELETE')::text,
                  'table missing'),
         'true'
  union all
  select 6, 'pg_cron: installed / lifecycle job active / ran in the last 15 min',
         exists (select 1 from pg_extension where extname = 'pg_cron')::text
         || ' / ' ||
         coalesce((select active::text from cron.job where jobname = 'sureseat-lifecycle'), 'missing')
         || ' / ' ||
         exists (select 1 from cron.job_run_details d
                 join cron.job j on j.jobid = d.jobid
                 where j.jobname = 'sureseat-lifecycle'
                   and d.status = 'succeeded'
                   and d.end_time > now() - interval '15 minutes')::text,
         'true / true / true'
  union all
  select 7, 'views in public (security_invoker)',
         coalesce((select string_agg(c.relname || ':' ||
                     case when coalesce(c.reloptions, '{}') @> array['security_invoker=true']
                            or coalesce(c.reloptions, '{}') @> array['security_invoker=on']
                          then 'invoker' else 'DEFINER' end, ', ' order by c.relname)
                   from pg_class c
                   where c.relnamespace = 'public'::regnamespace and c.relkind in ('v', 'm')),
                  'none'),
         'rides_public:invoker'
  union all
  select 8, 'SECURITY DEFINER functions in public callable by authenticated',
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
         'test_ban_me(), test_delete_my_reports()'
  union all
  select 9, 'functions in public callable by anon (trigger functions aside)',
         coalesce((select string_agg(p.oid::regprocedure::text, ', '
                                     order by p.oid::regprocedure::text)
                   from pg_proc p
                   where p.pronamespace = 'public'::regnamespace
                     and p.prorettype <> 'trigger'::regtype
                     and has_function_privilege('anon', p.oid, 'EXECUTE')),
                  'none'),
         'none'
  union all
  select 10, 'tables and views in public anon can read or write',
         coalesce((select string_agg(c.relname, ', ' order by c.relname)
                   from pg_class c
                   where c.relnamespace = 'public'::regnamespace
                     and c.relkind in ('r', 'v', 'm', 'p', 'f')
                     and has_table_privilege('anon', c.oid,
                                             'SELECT, INSERT, UPDATE, DELETE')),
                  'none'),
         'none'
  union all
  select 11, 'policies on public tables for anon or every role',
         coalesce((select string_agg(tablename || ': ' || policyname, ', '
                                     order by tablename, policyname)
                   from pg_policies
                   where schemaname = 'public'
                     and (roles && array['anon', 'public']::name[])),
                  'none'),
         'none'
  union all
  select 12, 'demo accounts signed up (for the record)',
         (select count(*)::text from auth.users
          where email like 'demo-%@example.com'),
         '8'
) checks
order by n;
