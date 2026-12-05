-- SureSeat · moderation: ban one user. WRITES (one row).
-- Copy the reported_user_id from open_reports.sql and write the reason (the
-- user sees it in their data export). It stops with an error, and changes
-- nothing, unless exactly one account with that id is not banned yet.
--
-- What a ban does (migration 0007): the user can no longer publish, edit,
-- request or accept a seat, write, report, upload a photo or change their
-- phone or plate (error SS008). They can still read, cancel, export their
-- data and delete their account.
--
-- Then, in the dashboard, also stop them signing in:
--   Authentication → Users → search the user id → ⋯ → Ban user → a long
--   duration (e.g. 876000h). Undo: unban_user.sql, then ⋯ → Unban user.
do $$
declare
  v_user   uuid := '00000000-0000-0000-0000-000000000000'; -- reported_user_id
  v_reason text := 'Why, in one line';
  v_count  integer;
begin
  update public.user_account
  set banned_at = now(),
      ban_reason = v_reason
  where user_id = v_user and banned_at is null;
  get diagnostics v_count = row_count;
  if v_count <> 1 then
    raise exception 'no unbanned account with id % (% rows): nothing changed', v_user, v_count;
  end if;
end
$$;
