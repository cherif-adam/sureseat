-- SureSeat · migration 0008: test hooks for tool/rls_check.dart.
--
-- Purpose: two functions that only a throwaway test account (email like
-- sureseat-test-…@example.com: the accounts rls_check and the phone test
-- create) may call, each acting on that account itself. They let rls_check
-- test what no app call is allowed to do:
--   1. test_ban_me(): bans the calling test account (user_account.banned_at,
--      reason 'rls_check'), so 0007's ban rules (SS008 on every write, no
--      photo upload, cancel / export / delete still possible) are tested
--      end to end. It can only ban: a ban is never lifted by it.
--   2. test_delete_my_reports(): deletes the reports the calling test
--      account filed. A report keeps its row when its reporter's account is
--      deleted (0007, for moderation), so without this every run would leave
--      unowned "open" reports in the moderation list.
-- Any other account gets error 42501 and nothing changes.
--
-- Risk: confirmation emails are off, so anyone could sign up with such an
-- address; the functions still act only on the caller's own account (ban
-- yourself, withdraw your own reports). Nobody else's data is reachable.
--
-- Old build (1.0.0+1): nothing changes for it.
--
-- Prerequisites:
--   • 0000–0007 applied.
--   • supabase/queries/17_checks_before_0008.sql: every row as expected.
--
-- Destructive or behaviour-narrowing statements: none (two new functions).
--
-- One transaction: if any statement fails, nothing changes.
-- Rollback (one statement, nothing else depends on them):
--   drop function public.test_ban_me(), public.test_delete_my_reports(),
--     private.is_test_account();
-- ─────────────────────────────────────────────────────────────────────────────

begin;

-- True for the calling account's email matching the test pattern.
create function private.is_test_account()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (select 1 from auth.users a
                 where a.id = auth.uid()
                   and a.email like 'sureseat-test-%@example.com')
$$;

create function public.test_ban_me()
returns void
language plpgsql security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not private.is_test_account() then
    raise exception 'test_accounts_only' using errcode = '42501';
  end if;
  update public.user_account
  set banned_at = coalesce(banned_at, now()),
      ban_reason = coalesce(ban_reason, 'rls_check')
  where user_id = auth.uid();
end;
$$;

create function public.test_delete_my_reports()
returns integer
language plpgsql security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  if auth.uid() is null or not private.is_test_account() then
    raise exception 'test_accounts_only' using errcode = '42501';
  end if;
  delete from public.reports where reporter_id = auth.uid();
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function
  public.test_ban_me(),
  public.test_delete_my_reports()
  from public, anon;
grant execute on function
  public.test_ban_me(),
  public.test_delete_my_reports()
  to authenticated;
revoke all on function private.is_test_account() from public, anon, authenticated;

commit;

-- Read-only summary: the two functions, callable by signed-in users only.
select p.oid::regprocedure::text as function,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_call,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_call
from pg_proc p
where p.oid in (to_regprocedure('public.test_ban_me()'),
                to_regprocedure('public.test_delete_my_reports()'))
order by 1;


-- ─────────────────────────────────────────────────────────────────────────────
-- Verification (read-only, after applying): supabase/queries/18_verify_0008.sql
-- Behaviour: tool/rls_check.dart, sections "Bans (0007)" and "Reports
-- (0007)" (skipped until 0008 is applied).
-- ─────────────────────────────────────────────────────────────────────────────
