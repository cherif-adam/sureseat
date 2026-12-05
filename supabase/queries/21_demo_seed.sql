-- SureSeat · query 21: demo seed. WRITES demo data only. Run after
-- migration 0009, query 20 and the two avatars policies. The eight
-- demo-…@example.com accounts below were signed up on 2026-11-24
-- by tool/create_demo_accounts.dart through the normal sign-up API (the
-- visitor's password lives only in env/*.json; the others were never kept).
--
-- What it does, in one transaction:
--   1. Registers the eight accounts in private.demo_users with their demo
--      profile (names marked "(demo)", no phone, no plate). An account that
--      doesn't exist is skipped, and step 3 shows it.
--   2. Runs private.reset_demo(): only rows of those eight accounts are
--      deleted and rebuilt (20 upcoming rides over the next 7 days, 9
--      bookings in every state, 3 conversations with 5 messages). Real
--      users' rows are never read or changed, and they never see demo rows
--      (0009's policies).
--   3. Shows the counts. Expected: 8 accounts, 20 rides all in the future,
--      9 bookings, 3 conversations, 5 messages.
-- Safe to run again: it rebuilds the same state with fresh dates (the
-- nightly job does exactly step 2).
-- Undo: `select private.demo_clear();` removes everything the demo accounts
-- made; then `delete from private.demo_users where role <> 'test';` makes
-- the accounts ordinary (and deletable) again.

begin;

insert into private.demo_users (user_id, role, seed_key, full_name, bio, vehicle_model, vehicle_colour)
select a.id, s.role, s.seed_key, s.full_name, s.bio, s.vehicle_model, s.vehicle_colour
from (values
  ('visitor', 'visitor',   'Nour (demo)',
     'Compte de démonstration : tout revient à zéro chaque nuit.', null, null),
  ('d1', 'driver', 'Sami B. (demo)',
     'Tunis ⇄ Sousse chaque semaine pour le travail. Ponctuel, musique douce.', 'Peugeot 208', 'Gris'),
  ('d2', 'driver', 'Leila M. (demo)',
     'Je rentre voir ma famille à Sfax le week-end.', 'Kia Picanto', 'Blanc'),
  ('d3', 'driver', 'Mehdi K. (demo)',
     'Étudiant à Monastir, trajets réguliers vers Tunis.', 'Renault Clio', 'Bleu'),
  ('d4', 'driver', 'Rania T. (demo)',
     'Trajets vers le sud, départs tôt le matin.', 'Volkswagen Polo', 'Noir'),
  ('p1', 'passenger', 'Youssef A. (demo)', null, null, null),
  ('p2', 'passenger', 'Amira H. (demo)', null, null, null),
  ('p3', 'passenger', 'Karim S. (demo)', null, null, null)
) as s(seed_key, role, full_name, bio, vehicle_model, vehicle_colour)
join auth.users a on a.email = 'demo-' || s.seed_key || '@example.com'
on conflict (user_id) do update
  set role = excluded.role, seed_key = excluded.seed_key,
      full_name = excluded.full_name, bio = excluded.bio,
      vehicle_model = excluded.vehicle_model, vehicle_colour = excluded.vehicle_colour;

select private.reset_demo();

commit;

-- Counts (read-only).
select 'demo accounts' as what, count(*)::text as value, '8' as expected
from private.demo_users where role <> 'test'
union all
select 'demo rides / of them in the future',
       count(*)::text || ' / ' || count(*) filter (where departure_at > now())::text,
       '20 / 20'
from public.rides where driver_id in (select user_id from private.demo_users)
union all
select 'demo bookings', count(*)::text, '9'
from public.bookings where passenger_id in (select user_id from private.demo_users)
union all
select 'demo conversations / messages',
       (select count(*)::text from public.conversations
        where passenger_id in (select user_id from private.demo_users))
       || ' / ' ||
       (select count(*)::text from public.messages
        where sender_id in (select user_id from private.demo_users)),
       '3 / 5';
