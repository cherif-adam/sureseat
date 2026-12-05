-- SureSeat · query 10: count the throwaway test accounts. READ-ONLY, one
-- SELECT statement, counts only (no email, name or id is shown).
--
-- Test accounts are created by tool/rls_check.dart and
-- integration_test/checklist_test.dart, always with an email like
--   sureseat-test-…@example.com
-- rls_check now deletes its own accounts at the end of each run
-- (delete_my_account, migration 0006); older runs left theirs behind.
-- Real accounts never match the pattern. Rows 6–7 show whether any real
-- account is linked to test data (a cleanup would remove those links).
-- Every row's value is text (counts are cast with ::text, or joined with ||)
-- so that UNION ALL can match the column types.
-- Row 8: rides whose driver deleted their account and that nobody can see
-- any more (each rls_check run leaves one: its account-deletion check).
select n, what, value
from (
  select 1 as n, 'all accounts'::text as what,
         (select count(*) from auth.users)::text as value
  union all
  select 2, 'test accounts (sureseat-test-…@example.com)',
         (select count(*) from auth.users
          where email like 'sureseat-test-%@example.com')::text
  union all
  select 3, 'test accounts by kind (rls_check / phone test / other)',
         (select count(*) filter (where email like 'sureseat-test-rls-%')
                 || ' / ' ||
                 count(*) filter (where email not like 'sureseat-test-rls-%'
                                    and email like 'sureseat-test-app-%')
                 || ' / ' ||
                 count(*) filter (where email not like 'sureseat-test-rls-%'
                                    and email not like 'sureseat-test-app-%')
          from auth.users where email like 'sureseat-test-%@example.com')
  union all
  select 4, 'real accounts (everything else)',
         (select count(*) from auth.users
          where email is null or email not like 'sureseat-test-%@example.com')::text
  union all
  select 5, 'rows of test accounts: rides / bookings / messages / phones',
         (select count(*) from public.rides r join auth.users a on a.id = r.driver_id
          where a.email like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.bookings b join auth.users a on a.id = b.passenger_id
          where a.email like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.messages m join auth.users a on a.id = m.sender_id
          where a.email like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.user_contacts c join auth.users a on a.id = c.user_id
          where a.email like 'sureseat-test-%@example.com')
  union all
  select 6, 'real accounts'' bookings on test rides',
         (select count(*) from public.bookings b
          join public.rides r on r.id = b.ride_id
          join auth.users d on d.id = r.driver_id
          join auth.users p on p.id = b.passenger_id
          where d.email like 'sureseat-test-%@example.com'
            and coalesce(p.email, '') not like 'sureseat-test-%@example.com')::text
  union all
  select 7, 'test accounts'' bookings or threads on real rides',
         ((select count(*) from public.bookings b
           join public.rides r on r.id = b.ride_id
           join auth.users d on d.id = r.driver_id
           join auth.users p on p.id = b.passenger_id
           where p.email like 'sureseat-test-%@example.com'
             and coalesce(d.email, '') not like 'sureseat-test-%@example.com')
          + (select count(*) from public.conversations c
             join public.rides r on r.id = c.ride_id
             join auth.users d on d.id = r.driver_id
             join auth.users p on p.id = c.passenger_id
             where p.email like 'sureseat-test-%@example.com'
               and coalesce(d.email, '') not like 'sureseat-test-%@example.com'))::text
  union all
  select 8, 'rides without a driver and nobody left on them (from deleted accounts)',
         (select count(*) from public.rides r
          where r.driver_id is null
            and not exists (select 1 from public.bookings b where b.ride_id = r.id)
            and not exists (select 1 from public.conversations c where c.ride_id = r.id))::text
) counts
order by n;
