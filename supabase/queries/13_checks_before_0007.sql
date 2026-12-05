-- SureSeat · query 13: checks before migration 0007 (trust: account record,
-- bans, blocks, reports, profile fields, private plate). The photo bucket is
-- not in 0007 (dashboard steps: docs/setup/avatars-storage.md, query 16).
-- READ-ONLY, one SELECT statement. Counts and object names only.
--
-- Must be as expected before running 0007:
--   1   1 / 1 / 1: 0006 is applied
--   2   none: nothing named like 0007's new objects exists yet
--   3   two equal numbers: every account has a profile row (0007 gives each
--       profile an account record; the numbers are the records it creates)
-- Row 4 is for the record:
--   4   accounts whose sign-up already sent terms_version (0 expected: the
--       app sends it only from this batch's build, not yet run against the
--       server)
select n, check_name, value, expected
from (
  select 1 as n, '0006 applied: user_contacts / delete_my_account() / export_my_data()'::text as check_name,
         (select count(*)::text from pg_class
          where relnamespace = 'public'::regnamespace and relname = 'user_contacts')
         || ' / ' ||
         (select count(*)::text from pg_proc
          where oid = to_regprocedure('public.delete_my_account()'))
         || ' / ' ||
         (select count(*)::text from pg_proc
          where oid = to_regprocedure('public.export_my_data()')) as value,
         '1 / 1 / 1'::text as expected
  union all
  select 2, '0007 objects that already exist',
         coalesce((select string_agg(x, ', ' order by x) from (
           select 'table ' || relname::text as x from pg_class
           where relnamespace = 'public'::regnamespace
             and relname in ('user_account', 'blocks', 'reports', 'vehicle_plates')
           union all
           select 'function ' || n.nspname || '.' || p.proname from pg_proc p
           join pg_namespace n on n.oid = p.pronamespace
           where (n.nspname = 'public' and p.proname = 'ride_driver_plate')
              or (n.nspname = 'private' and p.proname in
                   ('is_banned', 'refuse_banned', 'blocked_between', 'ride_driver',
                    'conversation_blocked', 'refuse_blocked', 'reports_before_insert'))
           union all
           select 'column users.' || attname::text from pg_attribute
           where attrelid = 'public.users'::regclass and not attisdropped
             and attname in ('bio', 'vehicle_model', 'vehicle_colour')
           union all
           select 'trigger ' || tgname::text from pg_trigger
           where not tgisinternal
             and tgname in ('a_refuse_banned', 'b_refuse_blocked',
                            'reports_rate_limit', 'reports_before_insert')
         ) o), 'none'),
         'none'
  union all
  select 3, 'profiles (public.users) / accounts (auth.users)',
         (select count(*)::text from public.users)
         || ' / ' ||
         (select count(*)::text from auth.users),
         'two equal numbers'
  union all
  select 4, 'accounts whose sign-up sent terms_version (for the record)',
         (select count(*)::text from auth.users
          where raw_user_meta_data ? 'terms_version'),
         '0'
) checks
order by n;
