-- SureSeat · query 7: checks before migration 0006 (hardening, private phone,
-- account deletion and export).
-- READ-ONLY, one SELECT statement. Counts and object names only: no phone
-- number, name or message text is shown.
--
-- Must be as expected before running 0006:
--   1        1 / 1: 0005 is applied
--   2        0: nothing named like 0006's new objects exists yet
--   3–7      0: rows the new length checks would refuse (else 0006 fails
--            and rolls back: send me the row)
--   8        true: postgres may delete from auth.users (delete_my_account)
--            and reference it (the re-created foreign key)
--   9        true: Postgres 17 (the "maintain" privilege 0006 revokes)
--  15        false: rides.driver_id accepts null (ON DELETE SET NULL)
-- Rows 10–12 are for the record:
--  10        phone numbers stored in users / readable as a Tunisian mobile
--            (the difference is dropped: it is not a number anyone can use)
--  11        cancel reasons that become codes / free texts that stay as written
--  12        messages_legacy rows (dropped by 0006; 4 expected)
--  13        sign-in methods used by existing accounts (auth.identities
--            providers; 'email' only expected: the app has no other)
--  14        rides without a driver today (0 expected: 0006 creates the
--            first ones, when an account is deleted)
select n, check_name, value, expected
from (
  select 1 as n, '0005 applied: view rides_public / cancel_ride(uuid, text)'::text as check_name,
         (select count(*)::text from pg_class
          where relnamespace = 'public'::regnamespace and relname = 'rides_public')
         || ' / ' ||
         (select count(*)::text from pg_proc
          where oid = to_regprocedure('public.cancel_ride(uuid, text)')) as value,
         '1 / 1'::text as expected
  union all
  select 2, '0006 objects that already exist',
         coalesce((select string_agg(x, ', ') from (
           select 'table ' || relname::text as x from pg_class
           where relnamespace = 'public'::regnamespace and relname = 'user_contacts'
           union all
           select 'function ' || proname::text from pg_proc
           where (pronamespace = 'public'::regnamespace
                  and proname in ('ride_contacts', 'delete_my_account', 'export_my_data'))
              or (pronamespace = 'private'::regnamespace
                  and proname in ('tn_mobile', 'users_before_write', 'rides_client_rules',
                                  'rate_limit', 'legacy_reason_code', 'sign_in_age_seconds'))
           union all
           select 'column ' || attrelid::regclass::text || '.' || attname::text from pg_attribute
           where attrelid in ('public.rides'::regclass, 'public.bookings'::regclass)
             and attname = 'cancel_reason_code' and not attisdropped) o), '0'),
         '0'
  union all
  select 3, 'users: full_name empty or over 80 characters',
         (select count(*)::text from public.users
          where full_name is null or char_length(btrim(full_name)) not between 1 and 80),
         '0'
  union all
  select 4, 'users: avatar_url over 500 characters',
         (select count(*)::text from public.users where char_length(avatar_url) > 500),
         '0'
  union all
  select 5, 'messages: empty or over 1000 characters',
         (select count(*)::text from public.messages
          where char_length(btrim(content)) not between 1 and 1000),
         '0'
  union all
  select 6, 'rides: description over 500 characters',
         (select count(*)::text from public.rides where char_length(description) > 500),
         '0'
  union all
  select 7, 'rides: old text columns too long',
         (select count(*)::text from public.rides
          where char_length(departure) > 100 or char_length(destination) > 100
             or char_length(driver_name) > 100 or char_length(driver_initials) > 10
             or char_length("time") > 20 or char_length(price) > 30),
         '0'
  union all
  select 8, 'postgres may delete from / reference auth.users',
         (has_table_privilege('postgres', 'auth.users', 'DELETE')
          and has_table_privilege('postgres', 'auth.users', 'REFERENCES'))::text,
         'true'
  union all
  select 9, 'Postgres 17 or later',
         (current_setting('server_version_num')::integer >= 170000)::text,
         'true'
  union all
  select 10, 'phones in users / readable as a Tunisian mobile',
         (select count(*)::text from public.users where phone_number is not null)
         || ' / ' ||
         (select count(*)::text from public.users
          where regexp_replace(translate(coalesce(phone_number, ''),
                                         '٠١٢٣٤٥٦٧٨٩', '0123456789'), '[^0-9]', '', 'g')
                ~ '^(00216|216)?[2459][0-9]{7}$'),
         'any / any'
  union all
  select 11, 'cancel reasons: ready-made labels / other texts',
         (select count(*)::text from (
            select cancel_reason from public.rides union all
            select cancel_reason from public.bookings) t
          where btrim(cancel_reason) in (
            'Changement de programme', 'Change of plans', 'تغيّر في البرنامج',
            'Problème de voiture', 'Voiture en panne', 'Car problem', 'عطل في السيارة',
            'J''ai trouvé un autre moyen', 'Found another way', 'وجدت وسيلة أخرى'))
         || ' / ' ||
         (select count(*)::text from (
            select cancel_reason from public.rides union all
            select cancel_reason from public.bookings) t
          where cancel_reason is not null
            and btrim(cancel_reason) not in (
            'Changement de programme', 'Change of plans', 'تغيّر في البرنامج',
            'Problème de voiture', 'Voiture en panne', 'Car problem', 'عطل في السيارة',
            'J''ai trouvé un autre moyen', 'Found another way', 'وجدت وسيلة أخرى')),
         'any / any'
  union all
  select 12, 'messages_legacy rows',
         (select count(*)::text from public.messages_legacy),
         '4'
  union all
  select 13, 'sign-in providers in use (accounts)',
         coalesce((select string_agg(provider || ' (' || n || ')', ', ' order by provider)
                   from (select provider, count(*)::text as n from auth.identities
                         group by provider) p), 'none'),
         'email (any count)'
  union all
  select 15, 'rides.driver_id is NOT NULL (must be false for ON DELETE SET NULL)',
         (select attnotnull::text from pg_attribute
          where attrelid = 'public.rides'::regclass and attname = 'driver_id'),
         'false'
  union all
  select 14, 'rides without a driver',
         (select count(*)::text from public.rides where driver_id is null),
         '0'
) checks
order by n;
