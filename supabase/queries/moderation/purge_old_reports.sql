-- SureSeat · moderation: delete reports handled more than 12 months ago.
-- WRITES. The privacy policy (legal/, version 2026-11-24) promises reports
-- are kept "at most 12 months after they were handled"; run this monthly
-- (docs/OPERATIONS.md, monthly step 6). Open reports are never touched.
--
-- First run only the SELECT (read-only preview), then the whole file.
select count(*) as reports_to_delete
from public.reports
where status in ('actioned', 'dismissed')
  and reviewed_at < now() - interval '12 months';

delete from public.reports
where status in ('actioned', 'dismissed')
  and reviewed_at < now() - interval '12 months';
