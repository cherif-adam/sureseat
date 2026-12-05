-- SureSeat · query 18: verify migration 0008 (test hooks). READ-ONLY, one
-- SELECT statement. Each row shows the live value next to the expected one.
-- Behaviour is proven by tool/rls_check.dart ("Bans (0007)", "Reports (0007)").
select n, check_name, value, expected
from (
  select 1 as n, 'functions callable by authenticated'::text as check_name,
         coalesce((select string_agg(p.oid::regprocedure::text, ', '
                                     order by p.oid::regprocedure::text)
                   from pg_proc p
                   where p.pronamespace = 'public'::regnamespace
                     and p.proname in ('test_ban_me', 'test_delete_my_reports')
                     and has_function_privilege('authenticated', p.oid, 'EXECUTE')),
                  'none') as value,
         'test_ban_me(), test_delete_my_reports()'::text as expected
  union all
  select 2, 'same functions callable by anon',
         (select count(*)::text from pg_proc p
          where p.pronamespace = 'public'::regnamespace
            and p.proname in ('test_ban_me', 'test_delete_my_reports')
            and has_function_privilege('anon', p.oid, 'EXECUTE')),
         '0'
  union all
  select 3, 'private.is_test_account() callable by authenticated / anon',
         coalesce((select has_function_privilege('authenticated', p.oid, 'EXECUTE')::text
                          || ' / ' || has_function_privilege('anon', p.oid, 'EXECUTE')::text
                   from pg_proc p where p.oid = to_regprocedure('private.is_test_account()')),
                  'missing'),
         'false / false'
  union all
  select 4, 'security definer, empty search_path (all three)',
         (select count(*)::text from pg_proc p
          where p.oid in (to_regprocedure('public.test_ban_me()'),
                          to_regprocedure('public.test_delete_my_reports()'),
                          to_regprocedure('private.is_test_account()'))
            and p.prosecdef
            and p.proconfig @> array['search_path=""']),
         '3'
  union all
  select 5, 'banned accounts right now',
         (select count(*)::text from public.user_account where banned_at is not null),
         '0'
) checks
order by n;
