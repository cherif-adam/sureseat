-- SureSeat · query 24: test that the shared demo visitor can't be deleted
-- (0009's users_keep_demo guard). Tries two deletes, EACH UNDONE WHATEVER
-- HAPPENS: nothing is deleted or changed, even if the guard is broken.
--
-- Why SQL and not rls_check: an API call can't be forced to roll back
-- (2026-11-24: a delete_my_account sent with "Prefer: tx=rollback,
-- handling=strict" still deleted the throwaway test account it was tried
-- on), so the API test would risk the real visitor account.
--
-- How it can't delete: each attempt runs inside a BEGIN … EXCEPTION block,
-- which Postgres runs as a subtransaction. If the delete is refused
-- (SS009, the guard), the error is caught and the block is rolled back. If
-- the delete is NOT refused (guard broken), the block raises its own error
-- (SS999) right after, which is caught the same way, so the delete is
-- rolled back too. The result is kept in a session setting (set outside the
-- blocks, so it survives) and read by the SELECT below.
--
-- Attempts:
--   1. delete the visitor's profile row (public.users), where the guard sits;
--   2. delete the visitor's auth user, as delete_my_account does (the
--      profile row goes by cascade, which must reach the same guard).
--
-- Expected result: "refused SS009 / refused SS009", visitor_still_there = 1.
-- "no privilege to try" in the second place means the SQL Editor's role
-- can't delete from auth.users at all (then attempt 1 is the proof).
do $$
declare
  v_id uuid;
  v_profile text := 'not run';
  v_auth text := 'not run';
begin
  select id into v_id from auth.users
  where email = 'demo-visitor@example.com';
  if v_id is null then
    perform set_config('sureseat.guard_test', 'visitor account not found', false);
    return;
  end if;

  begin
    delete from public.users where id = v_id;
    v_profile := 'NOT refused (undone)';
    raise exception 'undo' using errcode = 'SS999';
  exception
    when sqlstate 'SS009' then v_profile := 'refused SS009';
    when sqlstate 'SS999' then null;
    when others then v_profile := 'other error ' || sqlstate || ' (undone)';
  end;

  begin
    delete from auth.users where id = v_id;
    v_auth := 'NOT refused (undone)';
    raise exception 'undo' using errcode = 'SS999';
  exception
    when sqlstate 'SS009' then v_auth := 'refused SS009';
    when sqlstate 'SS999' then null;
    when insufficient_privilege then v_auth := 'no privilege to try';
    when others then v_auth := 'other error ' || sqlstate || ' (undone)';
  end;

  perform set_config('sureseat.guard_test', v_profile || ' / ' || v_auth, false);
end
$$;

select current_setting('sureseat.guard_test', true) as result,
       'refused SS009 / refused SS009' as expected,
       (select count(*) from auth.users
        where email = 'demo-visitor@example.com') as visitor_still_there,
       (select count(*) from private.demo_users where seed_key = 'visitor') as visitor_registered;
