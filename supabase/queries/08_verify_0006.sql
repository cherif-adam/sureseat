-- SureSeat · query 8: verify migration 0006. READ-ONLY, one SELECT statement.
-- Each row shows the live value next to what 0006 should have produced.
-- Behaviour (phone visibility, limits, deletion, export) is proven by
-- tool/rls_check.dart.
select n, check_name, value, expected
from (
  select 1 as n, 'user_contacts: RLS on / policies'::text as check_name,
         coalesce((select relrowsecurity::text from pg_class
                   where oid = to_regclass('public.user_contacts')), 'no table')
         || ' / ' ||
         (select count(*)::text from pg_policies
          where schemaname = 'public' and tablename = 'user_contacts') as value,
         'true / 4'::text as expected
  union all
  select 2, 'phones left in users (public)',
         (select count(*)::text from public.users where phone_number is not null),
         '0'
  union all
  select 3, 'new check constraints',
         (select count(*)::text from pg_constraint
          where conname in ('users_phone_number_empty_check', 'users_full_name_check',
                            'users_avatar_url_check', 'messages_content_check',
                            'rides_description_check', 'rides_old_text_check',
                            'user_contacts_phone_check', 'rides_cancel_reason_code_check',
                            'bookings_cancel_reason_code_check')),
         '9'
  union all
  select 4, 'triggers 0006 adds',
         coalesce((select string_agg(tgname::text, ', ' order by tgname) from pg_trigger
                   where not tgisinternal
                     and tgname in ('users_before_write', 'rides_client_rules',
                                    'rides_rate_limit', 'bookings_rate_limit',
                                    'conversations_rate_limit', 'messages_rate_limit')), 'none'),
         'bookings_rate_limit, conversations_rate_limit, messages_rate_limit, rides_client_rules, rides_rate_limit, users_before_write'
  union all
  select 5, 'foreign keys: on delete actions',
         (select string_agg(conname::text || '=' || confdeltype::text, ', ' order by conname)
          from pg_constraint
          where conname in ('users_id_fkey', 'bookings_passenger_id_fkey',
                            'messages_sender_id_fkey', 'rides_driver_id_fkey')),
         'bookings_passenger_id_fkey=c, messages_sender_id_fkey=c, rides_driver_id_fkey=n, users_id_fkey=c'
  union all
  select 6, 'functions callable by authenticated',
         (select string_agg(p.oid::regprocedure::text, ', ' order by p.oid::regprocedure::text) from pg_proc p
          where p.pronamespace = 'public'::regnamespace
            and p.proname in ('ride_contacts', 'cancel_booking', 'cancel_ride',
                              'delete_my_account', 'export_my_data')
            and has_function_privilege('authenticated', p.oid, 'EXECUTE')),
         'cancel_booking(uuid,text,text), cancel_ride(uuid,text,text), delete_my_account(), export_my_data(), ride_contacts(uuid)'
  union all
  select 7, 'same functions callable by anon',
         (select count(*)::text from pg_proc p
          where p.pronamespace = 'public'::regnamespace
            and p.proname in ('ride_contacts', 'cancel_booking', 'cancel_ride',
                              'delete_my_account', 'export_my_data', 'request_booking',
                              'accept_booking', 'reject_booking')
            and has_function_privilege('anon', p.oid, 'EXECUTE')),
         '0'
  union all
  select 8, 'old cancel functions (uuid, text) left',
         ((to_regprocedure('public.cancel_ride(uuid, text)') is not null)::integer
          + (to_regprocedure('public.cancel_booking(uuid, text)') is not null)::integer)::text,
         '0'
  union all
  select 9, 'anon privileges on app tables',
         (select count(*)::text from information_schema.role_table_grants
          where grantee = 'anon' and table_schema = 'public'
            and table_name in ('users', 'rides', 'bookings', 'messages', 'conversations',
                               'rides_public', 'user_contacts')),
         '0'
  union all
  select 10, 'truncate/trigger/references/maintain held by authenticated',
         (select count(*)::text from information_schema.role_table_grants
          where grantee = 'authenticated' and table_schema = 'public'
            and privilege_type in ('TRUNCATE', 'TRIGGER', 'REFERENCES', 'MAINTAIN')),
         '0'
  union all
  select 11, 'default privileges for anon in public (postgres)',
         (select count(*)::text from pg_default_acl d, aclexplode(d.defaclacl) a
          where d.defaclrole = 'postgres'::regrole
            and d.defaclnamespace = 'public'::regnamespace
            and a.grantee = 'anon'::regrole),
         '0'
  union all
  select 12, 'rides_public has cancel_reason_code',
         (select count(*)::text from pg_attribute
          where attrelid = 'public.rides_public'::regclass and attname = 'cancel_reason_code'),
         '1'
  union all
  select 13, 'stored reasons still equal to a ready-made label',
         (select count(*)::text from (
            select cancel_reason from public.rides union all
            select cancel_reason from public.bookings) t
          where private.legacy_reason_code(cancel_reason) is not null),
         '0'
  union all
  select 15, 'insert rules that require a driver (ride_bookable, conversations, messages)',
         ((select count(*) from pg_proc
           where oid = to_regprocedure('private.ride_bookable(uuid, integer)')
             and prosrc like '%driver_id is not null%')
          + (select count(*) from pg_policies
             where (tablename, policyname) in
                   (('conversations', 'conversations: passenger or driver starts one'),
                    ('messages', 'messages: conversation members send'))
               and with_check like '%driver_id IS NOT NULL%'))::text,
         '3'
  union all
  select 14, 'messages_legacy',
         coalesce(to_regclass('public.messages_legacy')::text, 'gone'),
         'gone'
) checks
order by n;
