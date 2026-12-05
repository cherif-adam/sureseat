-- SureSeat · migration 0010: fix private.reset_demo().
--
-- Purpose: 0009's reset_demo() inserted the demo messages with a ride_id
-- column, which public.messages lost in 0004 (a message belongs to a thread,
-- and the thread to the ride). PL/pgSQL checks column names only when a
-- statement first runs, so 0009 applied cleanly and query 21 failed with
-- 42703 (its transaction rolled back: nothing was registered or seeded).
-- This file replaces reset_demo() with the same body minus that column.
--
-- Audit of every column the 0009 functions use, against 0000–0008 (Claude,
-- 2026-11-24); query 22 checks the same list on the live tables:
--   • refuse_other_world(): bookings status/ride_id/passenger_id,
--     conversations ride_id/passenger_id, messages conversation_id/
--     sender_id/id, reports reporter_id/reported_user_id/ride_id/message_id,
--     blocks blocker_id/blocked_id, rides id/driver_id: all exist.
--   • demo_clear(), demo_ride(), keep_demo_login(), keep_demo_account(),
--     request_booking(), ride_bookable(), test_join_demo(): all exist.
--   • reset_demo(): messages.ride_id is the only mismatch (fixed here);
--     its rides, bookings and conversations columns exist.
-- rls_check on the live database after 0009 (2026-11-24): 302 passed,
-- 0 failed, 1 skipped (the visitor checks, left out on purpose until the
-- seed registers the visitor): real users still book, accept, open
-- threads, send messages, report and block; the fence holds both ways.
--
-- Old build (1.0.0+1): nothing changes for it.
--
-- Prerequisites:
--   • 0009 applied.
--   • supabase/queries/22_checks_before_0010.sql: every row as expected.
--
-- Destructive or behaviour-narrowing statements: CREATE OR REPLACE
-- private.reset_demo() only (owner, grants and the nightly job unchanged;
-- the job calls it by name). Nothing is run, deleted or updated by this file.
--
-- One transaction: if any statement fails, nothing changes.
-- Rollback: not useful (the 0009 body can't run); to stop the nightly
-- reset instead: select cron.unschedule('sureseat-demo-reset');
-- ─────────────────────────────────────────────────────────────────────────────

begin;

create or replace function private.reset_demo()
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_visitor uuid;
  v_p1 uuid;
  v_p2 uuid;
  v_p3 uuid;
  r1 uuid; r2 uuid; r7 uuid; r8 uuid; r13 uuid; v1 uuid; v2 uuid;
  c1 uuid; c2 uuid; c3 uuid;
begin
  perform private.demo_clear();

  select user_id into v_visitor from private.demo_users where seed_key = 'visitor';
  select user_id into v_p1 from private.demo_users where seed_key = 'p1';
  select user_id into v_p2 from private.demo_users where seed_key = 'p2';
  select user_id into v_p3 from private.demo_users where seed_key = 'p3';
  if v_visitor is null or v_p1 is null or v_p2 is null or v_p3 is null
     or (select count(*) from private.demo_users where role = 'driver') < 4 then
    return;  -- the seed hasn't registered every character yet
  end if;

  -- 18 rides by the four demo drivers, the next 7 days (Tunis time).
  r1 := private.demo_ride('d1', 'tn-tunis-tunis', 'tn-sousse-sousse', 1, '07:30', 8, 3, 120, 'medium', 'Station Bab Alioua');
  r2 := private.demo_ride('d2', 'tn-tunis-tunis', 'tn-sfax-sfax', 1, '08:00', 15, 3, 210, 'large', 'Place Barcelone');
  perform private.demo_ride('d3', 'tn-sousse-sousse', 'tn-tunis-tunis', 1, '17:30', 8, 2, 120, 'small', 'Gare de Sousse');
  perform private.demo_ride('d4', 'tn-tunis-tunis', 'tn-nabeul-nabeul', 2, '09:00', 4, 3, 75, 'medium', null);
  perform private.demo_ride('d1', 'tn-tunis-tunis', 'tn-bizerte-bizerte', 2, '18:00', 3.5, 3, 70, 'small', 'Bab Saadoun');
  perform private.demo_ride('d2', 'tn-sfax-sfax', 'tn-tunis-tunis', 2, '16:00', 15, 3, 210, 'large', null);
  r7 := private.demo_ride('d3', 'tn-tunis-tunis', 'tn-monastir-monastir', 3, '07:00', 9, 3, 150, 'medium', 'Station Bab Alioua');
  r8 := private.demo_ride('d4', 'tn-tunis-tunis', 'tn-medenine-djerba-houmt-souk', 3, '06:00', 25, 3, 330, 'large', null);
  perform private.demo_ride('d1', 'tn-sousse-sousse', 'tn-tunis-tunis', 3, '18:30', 8, 3, 120, 'medium', null);
  perform private.demo_ride('d2', 'tn-tunis-tunis', 'tn-kairouan-kairouan', 4, '08:30', 7.5, 2, 140, 'small', null);
  perform private.demo_ride('d3', 'tn-tunis-tunis', 'tn-sousse-sousse', 4, '14:00', 8, 4, 120, 'medium', null);
  perform private.demo_ride('d4', 'tn-nabeul-nabeul', 'tn-tunis-tunis', 4, '19:00', 4, 3, 75, 'small', null);
  r13 := private.demo_ride('d1', 'tn-tunis-tunis', 'tn-sfax-sfax', 5, '07:00', 15, 3, 210, 'medium', null);
  perform private.demo_ride('d2', 'tn-tunis-tunis', 'tn-mahdia-mahdia', 5, '09:30', 10, 3, 170, 'medium', null);
  perform private.demo_ride('d3', 'tn-bizerte-bizerte', 'tn-tunis-tunis', 5, '08:00', 3.5, 3, 70, 'small', null);
  perform private.demo_ride('d4', 'tn-tunis-tunis', 'tn-gabes-gabes', 6, '06:30', 20, 3, 300, 'large', null);
  perform private.demo_ride('d1', 'tn-monastir-monastir', 'tn-tunis-tunis', 6, '17:00', 9, 3, 150, 'medium', null);
  perform private.demo_ride('d3', 'tn-tunis-tunis', 'tn-nabeul-hammamet', 7, '10:00', 3.5, 3, 60, 'small', null);

  -- 2 rides by the visitor (My trips as a driver, with requests to answer).
  v1 := private.demo_ride('visitor', 'tn-tunis-tunis', 'tn-sousse-sousse', 2, '08:00', 8, 3, 120, 'medium', 'Station Bab Alioua');
  v2 := private.demo_ride('visitor', 'tn-sousse-sousse', 'tn-tunis-tunis', 6, '18:00', 8, 3, 120, 'medium', null);

  -- Bookings in every state.
  insert into public.bookings (ride_id, passenger_id, status, seats, created_at,
                               cancelled_by, cancel_reason_code, cancelled_at)
  values
    (r1,  v_visitor, 'accepted',  1, now() - interval '20 hours', null, null, null),
    (r1,  v_p1,      'accepted',  1, now() - interval '30 hours', null, null, null),
    (r2,  v_visitor, 'pending',   1, now() - interval '3 hours',  null, null, null),
    (r7,  v_visitor, 'rejected',  1, now() - interval '26 hours', null, null, null),
    (r13, v_visitor, 'cancelled', 1, now() - interval '28 hours', 'passenger',
          'schedule_change', now() - interval '5 hours'),
    (r8,  v_p2,      'pending',   1, now() - interval '2 hours',  null, null, null),
    (v1,  v_p1,      'pending',   1, now() - interval '50 minutes', null, null, null),
    (v1,  v_p2,      'accepted',  1, now() - interval '9 hours',  null, null, null),
    (v2,  v_p3,      'pending',   2, now() - interval '4 hours',  null, null, null);

  update public.rides r
  set available_seats = r.seats_total - coalesce((
        select sum(b.seats) from public.bookings b
        where b.ride_id = r.id and b.status = 'accepted'), 0)::integer
  where r.id in (r1, v1);

  -- 3 conversations.
  insert into public.conversations (ride_id, passenger_id, created_at)
    values (r1, v_visitor, now() - interval '19 hours') returning id into c1;
  insert into public.conversations (ride_id, passenger_id, created_at)
    values (r2, v_visitor, now() - interval '3 hours') returning id into c2;
  insert into public.conversations (ride_id, passenger_id, created_at)
    values (v1, v_p1, now() - interval '45 minutes') returning id into c3;

  -- messages has no ride_id since 0004: the thread gives the ride.
  insert into public.messages (conversation_id, sender_id, content, created_at)
  values
    (c1, v_visitor, 'Bonjour ! Je serai à la station Bab Alioua à 7h20.',
       now() - interval '19 hours'),
    (c1, private.ride_driver(r1), 'Parfait, à demain. Je vous attends devant l''entrée.',
       now() - interval '18 hours'),
    (c2, v_visitor, 'Bonjour, il reste de la place pour une valise moyenne ?',
       now() - interval '3 hours'),
    (c2, private.ride_driver(r2), 'Oui, pas de souci. Je confirme ce soir.',
       now() - interval '2 hours'),
    (c3, v_p1, 'Salam ! Vous passez par Hammam-Lif ? Je peux vous attendre là-bas.',
       now() - interval '40 minutes');
end;
$$;
revoke all on function private.reset_demo() from public, anon, authenticated;

commit;

-- Read-only summary: the new body no longer names messages.ride_id.
select (prosrc like '%insert into public.messages (conversation_id, sender_id, content, created_at)%')::text
         as messages_insert_fixed,
       prosecdef as security_definer,
       array_to_string(proconfig, ',') as settings
from pg_proc where oid = to_regprocedure('private.reset_demo()');


-- ─────────────────────────────────────────────────────────────────────────────
-- Verification (read-only, after applying): supabase/queries/23_verify_0010.sql
-- Then: supabase/queries/21_demo_seed.sql again, then query 20 (rows 16–17).
-- ─────────────────────────────────────────────────────────────────────────────
