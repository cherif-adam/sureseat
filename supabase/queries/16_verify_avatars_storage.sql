-- SureSeat · query 16: verify the profile-photo storage set up in the
-- dashboard (docs/setup/avatars-storage.md) after migration 0007.
-- READ-ONLY, one SELECT statement. Bucket settings and policy names /
-- expressions only (no file names or user data).
--
-- Every row's value should equal its expected column. Policy names are
-- matched by their start: the dashboard may append a few characters.
--
-- Each policy's two expressions are checked on their own (a policy's USING
-- decides which existing files it may touch, its WITH CHECK what a new or
-- changed file may be):
--   SELECT, DELETE  USING = own folder;  WITH CHECK empty
--   INSERT          USING empty;         WITH CHECK = own folder + ban check
--   UPDATE          USING = own folder;  WITH CHECK = own folder + ban check
-- "Own folder" means: the avatars bucket, first folder = the user's id, and
-- no OR that could widen it.
with ours as (
  select cmd::text as cmd,
         policyname::text as policyname,
         permissive::text as permissive,
         roles::text as roles,
         qual,
         with_check
  from pg_policies
  where schemaname = 'storage' and tablename = 'objects'
    and (policyname like 'avatars: owner reads own folder%'
         or policyname like 'avatars: owner uploads to own folder%'
         or policyname like 'avatars: owner replaces own files%'
         or policyname like 'avatars: owner removes own files%')
),
-- Each expression on its own row, judged by the same rule.
exprs as (
  select o.cmd, e.which, e.expr
  from ours o
  cross join lateral (values ('using', o.qual), ('check', o.with_check)) as e (which, expr)
),
judged as (
  select cmd, which,
         expr is null as empty,
         -- The rule as Postgres prints it: with or without "select" around
         -- auth.uid(), either side of the "=".
         coalesce(expr like '%bucket_id = ''avatars''::text%'
                  and (expr like '%(storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text%'
                       or expr like '%(storage.foldername(name))[1] = (auth.uid())::text%'
                       or expr like '%(( SELECT auth.uid() AS uid))::text = (storage.foldername(name))[1]%'
                       or expr like '%(auth.uid())::text = (storage.foldername(name))[1]%')
                  and expr not like '% OR %', false) as own_folder,
         coalesce(expr like '%NOT private.is_banned(%', false) as ban_check
  from exprs
),
checked as (
  select o.cmd, o.roles, o.permissive,
         case o.cmd
           when 'SELECT' then o.policyname like 'avatars: owner reads own folder%'
           when 'INSERT' then o.policyname like 'avatars: owner uploads to own folder%'
           when 'UPDATE' then o.policyname like 'avatars: owner replaces own files%'
           when 'DELETE' then o.policyname like 'avatars: owner removes own files%'
         end as name_ok,
         case o.cmd
           when 'INSERT' then u.empty
           else u.own_folder
         end as using_ok,
         case o.cmd
           when 'SELECT' then k.empty
           when 'DELETE' then k.empty
           else k.own_folder and k.ban_check
         end as check_ok
  from ours o
  join judged u on u.cmd = o.cmd and u.which = 'using'
  join judged k on k.cmd = o.cmd and k.which = 'check'
)
select n, check_name, value, expected
from (
  select 1 as n, 'avatars bucket: public / size limit / types'::text as check_name,
         coalesce((select public::text || ' / ' || file_size_limit::text || ' / '
                          || array_to_string(allowed_mime_types, ',')
                   from storage.buckets where id = 'avatars'), 'missing') as value,
         'true / 2097152 / image/jpeg,image/png,image/webp'::text as expected
  union all
  select 2, 'the four policies, by operation',
         coalesce((select string_agg(cmd, ', ' order by cmd) from ours), 'none'),
         'DELETE, INSERT, SELECT, UPDATE'
  union all
  select 3 + o.i, o.cmd || ' policy: roles / permissive / name / USING / WITH CHECK',
         coalesce((select c.roles || ' / ' || c.permissive || ' / '
                          || c.name_ok::text || ' / ' || c.using_ok::text
                          || ' / ' || c.check_ok::text
                   from checked c where c.cmd = o.cmd
                   limit 1), 'missing'),
         '{authenticated} / PERMISSIVE / true / true / true'
  from (values (0, 'SELECT'), (1, 'INSERT'), (2, 'UPDATE'), (3, 'DELETE')) as o (i, cmd)
  union all
  -- Policies on storage.objects that name no bucket apply to every bucket,
  -- avatars included, and could open it wider than the four above.
  select 7, 'other policies on storage.objects that name no bucket',
         (select count(*)::text from pg_policies
          where schemaname = 'storage' and tablename = 'objects'
            and policyname not like 'avatars: owner %'
            and coalesce(qual, '') || coalesce(with_check, '') not like '%bucket_id%'),
         '0'
  union all
  select 8, 'private.is_banned(uuid) callable by authenticated (policies 2 and 3)',
         coalesce((select has_function_privilege('authenticated', p.oid, 'EXECUTE')::text
                   from pg_proc p where p.oid = to_regprocedure('private.is_banned(uuid)')),
                  'missing: apply 0007 first'),
         'true'
) checks
order by n;
