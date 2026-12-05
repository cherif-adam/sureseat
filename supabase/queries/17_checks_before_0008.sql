-- SureSeat · query 17: checks before migration 0008 (test hooks for
-- rls_check). READ-ONLY, one SELECT statement. Counts and object names only.
--
-- Must be as expected before running 0008:
--   1   1 / 1 / 1: 0007 is applied (user_account, reports, is_banned)
--   2   none: nothing named like 0008's functions exists yet
-- Row 3 is for the record:
--   3   test accounts that exist right now (0 expected: rls_check and the
--       phone test delete their own accounts at the end of a run)
select n, check_name, value, expected
from (
  select 1 as n, '0007 applied: user_account / reports / private.is_banned(uuid)'::text as check_name,
         (select count(*)::text from pg_class
          where relnamespace = 'public'::regnamespace and relname = 'user_account')
         || ' / ' ||
         (select count(*)::text from pg_class
          where relnamespace = 'public'::regnamespace and relname = 'reports')
         || ' / ' ||
         (select count(*)::text from pg_proc
          where oid = to_regprocedure('private.is_banned(uuid)')) as value,
         '1 / 1 / 1'::text as expected
  union all
  select 2, '0008 objects that already exist',
         coalesce((select string_agg(n.nspname || '.' || p.proname, ', ' order by 1)
                   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                   where (n.nspname = 'public' and p.proname in ('test_ban_me', 'test_delete_my_reports'))
                      or (n.nspname = 'private' and p.proname = 'is_test_account')), 'none'),
         'none'
  union all
  select 3, 'test accounts right now (for the record)',
         (select count(*)::text from auth.users
          where email like 'sureseat-test-%@example.com'),
         '0'
) checks
order by n;
