-- SureSeat · query 14: verify migration 0007. READ-ONLY, one SELECT statement.
-- Each row shows the live value next to what 0007 should have produced.
-- Behaviour (bans, blocks, reports, plate visibility, export) is proven by
-- tool/rls_check.dart (new sections after 0007). The photo bucket and its
-- policies are created in the dashboard and checked by query 16.
select n, check_name, value, expected
from (
  select 1 as n, 'new tables: RLS on'::text as check_name,
         coalesce((select string_agg(relname::text || '=' || relrowsecurity::text, ', '
                                     order by relname)
                   from pg_class
                   where relnamespace = 'public'::regnamespace
                     and relname in ('user_account', 'blocks', 'reports', 'vehicle_plates')),
                  'none') as value,
         'blocks=true, reports=true, user_account=true, vehicle_plates=true'::text as expected
  union all
  select 2, 'policies per new table',
         coalesce((select string_agg(tablename::text || '=' || c::text, ', ' order by tablename)
                   from (select tablename, count(*) as c from pg_policies
                         where schemaname = 'public'
                           and tablename in ('user_account', 'blocks', 'reports', 'vehicle_plates')
                         group by tablename) t), 'none'),
         'blocks=3, reports=2, user_account=1, vehicle_plates=4'
  union all
  select 3, 'account records / profiles',
         (select count(*)::text from public.user_account)
         || ' / ' ||
         (select count(*)::text from public.users),
         'two equal numbers'
  union all
  select 4, 'banned / blocks / reports / plates (nothing yet)',
         (select count(*)::text from public.user_account where banned_at is not null)
         || ' / ' || (select count(*)::text from public.blocks)
         || ' / ' || (select count(*)::text from public.reports)
         || ' / ' || (select count(*)::text from public.vehicle_plates),
         '0 / 0 / 0 / 0'
  union all
  select 5, 'new users columns',
         (select string_agg(attname::text, ', ' order by attname) from pg_attribute
          where attrelid = 'public.users'::regclass and not attisdropped
            and attname in ('bio', 'vehicle_model', 'vehicle_colour')),
         'bio, vehicle_colour, vehicle_model'
  union all
  select 6, 'triggers 0007 adds (table.trigger)',
         (select string_agg(tgrelid::regclass::text || '.' || tgname::text, ', '
                            order by tgrelid::regclass::text, tgname)
          from pg_trigger
          where not tgisinternal
            and tgname in ('a_refuse_banned', 'b_refuse_blocked',
                           'reports_rate_limit', 'reports_before_insert')),
         'bookings.a_refuse_banned, bookings.b_refuse_blocked, conversations.a_refuse_banned, '
         || 'conversations.b_refuse_blocked, messages.a_refuse_banned, messages.b_refuse_blocked, '
         || 'reports.a_refuse_banned, reports.reports_before_insert, reports.reports_rate_limit, '
         || 'rides.a_refuse_banned, user_contacts.a_refuse_banned, users.a_refuse_banned, '
         || 'vehicle_plates.a_refuse_banned'
  union all
  select 7, 'functions callable by authenticated',
         (select string_agg(p.oid::regprocedure::text, ', ' order by p.oid::regprocedure::text)
          from pg_proc p
          where p.pronamespace = 'public'::regnamespace
            and p.proname in ('ride_driver_plate', 'ride_contacts', 'export_my_data')
            and has_function_privilege('authenticated', p.oid, 'EXECUTE')),
         'export_my_data(), ride_contacts(uuid), ride_driver_plate(uuid)'
  union all
  select 8, 'same functions callable by anon',
         (select count(*)::text from pg_proc p
          where p.pronamespace = 'public'::regnamespace
            and p.proname in ('ride_driver_plate', 'ride_contacts', 'export_my_data',
                              'handle_new_user')
            and has_function_privilege('anon', p.oid, 'EXECUTE')),
         '0'
  union all
  select 9, 'replaced functions carry the 0007 change',
         (select string_agg(p.proname::text || '=' || (case p.proname
                   when 'handle_new_user' then p.prosrc like '%user_account%'
                   when 'rate_limit' then p.prosrc like '%''reports''%'
                   when 'ride_contacts' then p.prosrc like '%blocked_between%'
                   when 'export_my_data' then p.prosrc like '%sureseat-export-2%'
                 end)::text, ', ' order by p.proname)
          from pg_proc p
          where (p.pronamespace = 'public'::regnamespace
                 and p.proname in ('handle_new_user', 'ride_contacts', 'export_my_data'))
             or (p.pronamespace = 'private'::regnamespace and p.proname = 'rate_limit')),
         'export_my_data=true, handle_new_user=true, rate_limit=true, ride_contacts=true'
  union all
  select 10, 'tables anon can read',
         (select count(*)::text from pg_class c
          where c.relnamespace = 'public'::regnamespace
            and c.relname in ('user_account', 'blocks', 'reports', 'vehicle_plates')
            and has_table_privilege('anon', c.oid, 'SELECT')),
         '0'
) checks
order by n;
