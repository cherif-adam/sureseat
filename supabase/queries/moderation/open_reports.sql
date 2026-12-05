-- SureSeat · moderation: open reports, oldest first. READ-ONLY.
-- Run it weekly (docs/OPERATIONS.md). It shows people's names, the reason,
-- the reporter's own words and the reported message's text (copied when the
-- report was filed): moderation data, keep it in the SQL Editor. No email,
-- phone number or plate is shown.
--
-- Next steps: close_report.sql (actioned or dismissed), ban_user.sql.
select r.id                                    as report_id,
       r.created_at,
       r.reason,
       r.details,
       r.message_excerpt,
       rep.full_name                           as reporter,
       tgt.full_name                           as reported_user,
       r.reported_user_id,
       r.ride_id,
       ride.departure || ' → ' || ride.destination as ride_route,
       ride.departure_at,
       -- Reports on the same person that were not dismissed, this one included.
       (select count(*) from public.reports o
        where o.reported_user_id = r.reported_user_id
          and o.status <> 'dismissed')          as reports_on_this_user,
       acc.banned_at                           as reported_user_banned_at
from public.reports r
left join public.users rep on rep.id = r.reporter_id
left join public.users tgt on tgt.id = r.reported_user_id
left join public.rides ride on ride.id = r.ride_id
left join public.user_account acc on acc.user_id = r.reported_user_id
where r.status = 'open'
order by r.created_at;
