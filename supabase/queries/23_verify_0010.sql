-- SureSeat · query 23: verify migration 0010 (fix reset_demo). READ-ONLY,
-- one SELECT statement. Each row shows the live value next to the expected
-- one. Then run query 21 (the seed) again, then query 20 (rows 16–17).
select n, check_name, value, expected
from (
  select 1 as n, 'reset_demo inserts messages without ride_id'::text as check_name,
         (select (prosrc like '%insert into public.messages (conversation_id, sender_id, content, created_at)%'
                  and prosrc not like '%messages (ride_id%')::text
          from pg_proc where oid = to_regprocedure('private.reset_demo()')) as value,
         'true'::text as expected
  union all
  select 2, 'reset_demo: security definer / empty search_path',
         (select prosecdef::text || ' / '
                 || (coalesce(array_to_string(proconfig, ','), '') like '%search_path=""%')::text
          from pg_proc where oid = to_regprocedure('private.reset_demo()')),
         'true / true'
  union all
  select 3, 'reset_demo callable by authenticated / anon',
         has_function_privilege('authenticated', 'private.reset_demo()', 'EXECUTE')::text
         || ' / ' || has_function_privilege('anon', 'private.reset_demo()', 'EXECUTE')::text,
         'false / false'
  union all
  select 4, 'nightly job still calls it',
         coalesce((select schedule || ' ' || command || ' active=' || active::text
                   from cron.job where jobname = 'sureseat-demo-reset'), 'missing'),
         '0 2 * * * select private.reset_demo() active=true'
) checks
order by n;
