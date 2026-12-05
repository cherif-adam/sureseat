-- SureSeat · query 11: preview of query 12 (cleanup of test data).
-- READ-ONLY, one SELECT statement, counts only (no email, name or id).
--
-- Shows exactly what query 12 would delete, with the same definitions:
--   • test accounts: auth.users whose email is like sureseat-test-%@example.com
--     (created by tool/rls_check.dart and the phone test; real accounts never
--     match), with their profile, phone, bookings, threads and messages;
--   • rides to delete: the rides those accounts drive, plus "orphan" rides:
--     no driver (its account was deleted), cancelled with account_deleted,
--     and no booking or thread left on them (rls_check's account-deletion
--     check leaves one per run).
-- "expected" is what query 10 showed on 2026-11-23; query 12 aborts if the
-- live numbers differ from these. Row 9 must be 0 / 0 / 0.
select n, what, value, expected
from (
  select 1 as n, 'test accounts to delete'::text as what,
         (select count(*) from auth.users
          where email like 'sureseat-test-%@example.com')::text as value,
         '70'::text as expected
  union all
  select 2, 'of which rls_check / phone test / other',
         (select count(*) filter (where email like 'sureseat-test-rls-%')
                 || ' / ' ||
                 count(*) filter (where email not like 'sureseat-test-rls-%'
                                    and email like 'sureseat-test-app-%')
                 || ' / ' ||
                 count(*) filter (where email not like 'sureseat-test-rls-%'
                                    and email not like 'sureseat-test-app-%')
          from auth.users where email like 'sureseat-test-%@example.com'),
         '45 / 25 / 0'
  union all
  select 3, 'real accounts kept',
         (select count(*) from auth.users
          where coalesce(email, '') not like 'sureseat-test-%@example.com')::text,
         '7'
  union all
  select 4, 'rides to delete: test drivers'' / orphan driverless',
         (select count(*) from public.rides r join auth.users a on a.id = r.driver_id
          where a.email like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.rides r
          where r.driver_id is null
            and r.cancel_reason_code = 'account_deleted'
            and not exists (select 1 from public.bookings b where b.ride_id = r.id)
            and not exists (select 1 from public.conversations c where c.ride_id = r.id)),
         '2 / 1'
  union all
  select 5, 'bookings / threads / messages / phones to delete',
         (select count(*) from public.bookings b
          left join auth.users p on p.id = b.passenger_id
          left join public.rides r on r.id = b.ride_id
          left join auth.users d on d.id = r.driver_id
          where p.email like 'sureseat-test-%@example.com'
             or d.email like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.conversations c
          left join auth.users p on p.id = c.passenger_id
          left join public.rides r on r.id = c.ride_id
          left join auth.users d on d.id = r.driver_id
          where p.email like 'sureseat-test-%@example.com'
             or d.email like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.messages m
          join public.conversations c on c.id = m.conversation_id
          left join auth.users s on s.id = m.sender_id
          left join auth.users p on p.id = c.passenger_id
          left join public.rides r on r.id = c.ride_id
          left join auth.users d on d.id = r.driver_id
          where s.email like 'sureseat-test-%@example.com'
             or p.email like 'sureseat-test-%@example.com'
             or d.email like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.user_contacts c join auth.users a on a.id = c.user_id
          where a.email like 'sureseat-test-%@example.com'),
         '(removed with the accounts and rides)'
  union all
  select 6, 'rides kept: real drivers'' / other driverless',
         (select count(*) from public.rides r join auth.users a on a.id = r.driver_id
          where coalesce(a.email, '') not like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.rides r
          where r.driver_id is null
            and not (r.cancel_reason_code is not distinct from 'account_deleted'
                     and not exists (select 1 from public.bookings b where b.ride_id = r.id)
                     and not exists (select 1 from public.conversations c where c.ride_id = r.id))),
         '(unchanged by query 12)'
  union all
  select 7, 'real accounts'' bookings / threads / messages / phones (kept)',
         (select count(*) from public.bookings b join auth.users a on a.id = b.passenger_id
          where coalesce(a.email, '') not like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.conversations c join auth.users a on a.id = c.passenger_id
          where coalesce(a.email, '') not like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.messages m join auth.users a on a.id = m.sender_id
          where coalesce(a.email, '') not like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.user_contacts c join auth.users a on a.id = c.user_id
          where coalesce(a.email, '') not like 'sureseat-test-%@example.com'),
         '(unchanged by query 12)'
  union all
  select 8, 'profiles without an account (should not exist)',
         (select count(*) from public.users u
          where not exists (select 1 from auth.users a where a.id = u.id))::text,
         '0'
  union all
  select 9, 'REAL rows the cleanup would remove: bookings / threads / messages',
         (select count(*) from public.bookings b
          join public.rides r on r.id = b.ride_id
          join auth.users d on d.id = r.driver_id
          join auth.users p on p.id = b.passenger_id
          where d.email like 'sureseat-test-%@example.com'
            and coalesce(p.email, '') not like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.conversations c
          join auth.users p on p.id = c.passenger_id
          join public.rides r on r.id = c.ride_id
          left join auth.users d on d.id = r.driver_id
          where coalesce(p.email, '') not like 'sureseat-test-%@example.com'
            and d.email like 'sureseat-test-%@example.com')
         || ' / ' ||
         (select count(*) from public.messages m
          join auth.users s on s.id = m.sender_id
          join public.conversations c on c.id = m.conversation_id
          left join auth.users p on p.id = c.passenger_id
          left join public.rides r on r.id = c.ride_id
          left join auth.users d on d.id = r.driver_id
          where coalesce(s.email, '') not like 'sureseat-test-%@example.com'
            and (p.email like 'sureseat-test-%@example.com'
                 or d.email like 'sureseat-test-%@example.com')),
         '0 / 0 / 0'
) preview
order by n;
