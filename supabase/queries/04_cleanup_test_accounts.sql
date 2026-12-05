-- SureSeat · query 4: delete ALL test accounts and their data.
-- WRITES DATA. Run only when you want the test accounts gone.
--
-- Test accounts are the ones created by tool/rls_check.dart and
-- integration_test/checklist_test.dart. Every one of them has an email like
--   sureseat-test-…@example.com
-- Real accounts never match that pattern, so they are not touched.
--
-- One transaction: if any statement fails, nothing is deleted.
-- The final SELECT should show 0 remaining test accounts.
-- (public.messages_legacy is not touched: it has no test-account rows.)

begin;

create temporary table _test_users on commit drop as
  select id from auth.users where email like 'sureseat-test-%@example.com';

-- Rows that point at the test users without ON DELETE CASCADE go first.
delete from public.messages      where sender_id    in (select id from _test_users);
delete from public.conversations where passenger_id in (select id from _test_users);
delete from public.bookings      where passenger_id in (select id from _test_users);
-- Their rides (cascades to the bookings, threads and messages of those rides).
delete from public.rides         where driver_id    in (select id from _test_users);
-- Profiles, then the auth accounts (auth sessions/identities cascade).
delete from public.users         where id           in (select id from _test_users);
delete from auth.users           where id           in (select id from _test_users);

commit;

select count(*) as remaining_test_accounts
from auth.users
where email like 'sureseat-test-%@example.com';
