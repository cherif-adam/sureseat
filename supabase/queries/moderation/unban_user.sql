-- SureSeat · moderation: lift one ban. WRITES (one row).
-- It stops with an error, and changes nothing, unless exactly one banned
-- account has that id. Then, in the dashboard: Authentication → Users →
-- the user → ⋯ → Unban user.
do $$
declare
  v_user  uuid := '00000000-0000-0000-0000-000000000000'; -- user id
  v_count integer;
begin
  update public.user_account
  set banned_at = null,
      ban_reason = null
  where user_id = v_user and banned_at is not null;
  get diagnostics v_count = row_count;
  if v_count <> 1 then
    raise exception 'no banned account with id % (% rows): nothing changed', v_user, v_count;
  end if;
end
$$;
