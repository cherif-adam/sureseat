-- SureSeat · moderation: close one report. WRITES (one row).
-- Copy the report_id from open_reports.sql, choose the outcome, write a
-- short note, then run. It stops with an error, and changes nothing, unless
-- exactly one open report has that id.
do $$
declare
  v_report  uuid := '00000000-0000-0000-0000-000000000000'; -- report_id
  v_outcome text := 'dismissed';  -- 'actioned' (you acted: ban, warning) or 'dismissed'
  v_note    text := 'Why, in one line';
  v_count   integer;
begin
  update public.reports
  set status = v_outcome,
      reviewed_at = now(),
      moderator_note = v_note
  where id = v_report and status = 'open';
  get diagnostics v_count = row_count;
  if v_count <> 1 then
    raise exception 'no open report with id % (% rows): nothing changed', v_report, v_count;
  end if;
end
$$;
