-- SureSeat · query 12: delete the throwaway test accounts and their data,
-- plus the orphan driverless rides left by rls_check's deletion check.
-- WRITES DATA. Run query 11 (read-only preview) first; run this only if its
-- numbers match the expected ones below.
--
-- Deleted:
--   • every auth.users account whose email is like sureseat-test-%@example.com
--     (rls_check and phone-test accounts; real accounts never match), and
--     through ON DELETE CASCADE (0006) its profile, phone, bookings, threads
--     and messages (auth identities and sessions cascade in the auth schema);
--   • the rides those accounts drive (their bookings, threads and messages
--     cascade);
--   • orphan rides: driver_id null (account deleted), cancelled with
--     account_deleted, and no booking or thread left on them.
-- Kept: the 7 real accounts and everything of theirs.
--
-- Safety: one transaction. The DO block aborts with an error, and nothing
-- is deleted, if
--   • the numbers to delete differ from what query 10 showed (70 accounts,
--     2 test drivers' rides, 1 orphan ride) or the real accounts are not 7;
--   • any real account's booking, thread or message would go with them;
--   • afterwards, any count about real accounts changed, a test account is
--     left, or a driverless ride other than the orphan disappeared.
-- If it stops with an error: nothing changed; send me the message.
--
-- Rollback: none (deleted rows are gone); the checks above are the guard.

begin;

do $$
declare
  -- From query 10 (2026-11-23). If query 11 shows other numbers, don't edit
  -- these: tell Claude, so the change is reviewed.
  c_test_accounts constant bigint := 70;
  c_real_accounts constant bigint := 7;
  c_test_rides    constant bigint := 2;
  c_orphan_rides  constant bigint := 1;

  c_pattern constant text := 'sureseat-test-%@example.com';

  -- Counts about real accounts; must be identical before and after.
  c_real_sql constant text := $q$
    select jsonb_build_object(
      'accounts', (select count(*) from auth.users
                   where coalesce(email, '') not like $1),
      'profiles', (select count(*) from public.users u join auth.users a on a.id = u.id
                   where coalesce(a.email, '') not like $1),
      'rides',    (select count(*) from public.rides r join auth.users a on a.id = r.driver_id
                   where coalesce(a.email, '') not like $1),
      'bookings', (select count(*) from public.bookings b join auth.users a on a.id = b.passenger_id
                   where coalesce(a.email, '') not like $1),
      'threads',  (select count(*) from public.conversations c join auth.users a on a.id = c.passenger_id
                   where coalesce(a.email, '') not like $1),
      'messages', (select count(*) from public.messages m join auth.users a on a.id = m.sender_id
                   where coalesce(a.email, '') not like $1),
      'phones',   (select count(*) from public.user_contacts c join auth.users a on a.id = c.user_id
                   where coalesce(a.email, '') not like $1))
  $q$;

  v_users       uuid[];
  v_test_rides  uuid[];
  v_orphans     uuid[];
  v_rides       uuid[];
  v_real_before jsonb;
  v_real_after  jsonb;
  v_driverless_before bigint;
  v_driverless_after  bigint;
  v_n bigint;
begin
  -- 1. What will go.
  select coalesce(array_agg(id), '{}') into v_users
  from auth.users where email like c_pattern;

  select coalesce(array_agg(id), '{}') into v_test_rides
  from public.rides where driver_id = any (v_users);

  select coalesce(array_agg(r.id), '{}') into v_orphans
  from public.rides r
  where r.driver_id is null
    and r.cancel_reason_code = 'account_deleted'
    and not exists (select 1 from public.bookings b where b.ride_id = r.id)
    and not exists (select 1 from public.conversations c where c.ride_id = r.id);

  v_rides := v_test_rides || v_orphans;

  -- 2. Checks before deleting anything.
  if cardinality(v_users) <> c_test_accounts then
    raise exception 'test accounts: % found, % expected', cardinality(v_users), c_test_accounts;
  end if;
  select count(*) into v_n from auth.users where coalesce(email, '') not like c_pattern;
  if v_n <> c_real_accounts then
    raise exception 'real accounts: % found, % expected', v_n, c_real_accounts;
  end if;
  if cardinality(v_test_rides) <> c_test_rides then
    raise exception 'test drivers'' rides: % found, % expected', cardinality(v_test_rides), c_test_rides;
  end if;
  if cardinality(v_orphans) <> c_orphan_rides then
    raise exception 'orphan rides: % found, % expected', cardinality(v_orphans), c_orphan_rides;
  end if;

  select count(*) into v_n from public.bookings
  where ride_id = any (v_rides) and not (passenger_id = any (v_users));
  if v_n <> 0 then
    raise exception '% real booking(s) on rides to delete', v_n;
  end if;
  select count(*) into v_n from public.conversations
  where ride_id = any (v_rides) and not (passenger_id = any (v_users));
  if v_n <> 0 then
    raise exception '% real thread(s) on rides to delete', v_n;
  end if;
  select count(*) into v_n
  from public.messages m join public.conversations c on c.id = m.conversation_id
  where (c.ride_id = any (v_rides) or c.passenger_id = any (v_users))
    and not (m.sender_id = any (v_users));
  if v_n <> 0 then
    raise exception '% real message(s) in threads to delete', v_n;
  end if;

  execute c_real_sql into v_real_before using c_pattern;
  select count(*) into v_driverless_before from public.rides where driver_id is null;

  -- 3. Delete: rides first (so no test ride is left without a driver), then
  --    the accounts (profile, phone, bookings, threads, messages cascade).
  delete from public.rides where id = any (v_rides);
  get diagnostics v_n = row_count;
  if v_n <> c_test_rides + c_orphan_rides then
    raise exception 'rides deleted: %, expected %', v_n, c_test_rides + c_orphan_rides;
  end if;

  delete from auth.users where id = any (v_users);
  get diagnostics v_n = row_count;
  if v_n <> c_test_accounts then
    raise exception 'accounts deleted: %, expected %', v_n, c_test_accounts;
  end if;

  -- 4. Checks after.
  select count(*) into v_n from auth.users where email like c_pattern;
  if v_n <> 0 then
    raise exception '% test account(s) left', v_n;
  end if;
  select count(*) into v_n from public.users u
  where u.id = any (v_users);
  if v_n <> 0 then
    raise exception '% test profile(s) left', v_n;
  end if;
  execute c_real_sql into v_real_after using c_pattern;
  if v_real_after is distinct from v_real_before then
    raise exception 'real accounts'' data changed: before %, after %', v_real_before, v_real_after;
  end if;
  if (v_real_after ->> 'accounts')::bigint <> c_real_accounts then
    raise exception 'real accounts after: %, expected %', v_real_after ->> 'accounts', c_real_accounts;
  end if;
  select count(*) into v_driverless_after from public.rides where driver_id is null;
  if v_driverless_after <> v_driverless_before - c_orphan_rides then
    raise exception 'driverless rides: % before, % after, % expected',
      v_driverless_before, v_driverless_after, v_driverless_before - c_orphan_rides;
  end if;

  raise notice 'deleted % test accounts and % rides; real accounts kept: %',
    c_test_accounts, c_test_rides + c_orphan_rides, v_real_after;
end
$$;

commit;

-- Read-only result: expect 0 test accounts, 7 real accounts.
select (select count(*) from auth.users
        where email like 'sureseat-test-%@example.com')                    as test_accounts_left,
       (select count(*) from auth.users
        where coalesce(email, '') not like 'sureseat-test-%@example.com')  as real_accounts;
