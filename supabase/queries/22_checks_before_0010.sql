-- SureSeat · query 22: checks before migration 0010 (fix reset_demo).
-- READ-ONLY, one SELECT statement. Object and column names only.
--
-- Must be as expected before running 0010:
--   1   true / 0: 0009 is applied, and no demo account is registered yet
--       (query 21 rolled back)
--   2   false: messages has no ride_id (the cause of query 21's 42703)
--   3   none: every column the 0009/0010 functions read or write exists on
--       the live tables (the list in 0010's header)
select n, check_name, value, expected
from (
  select 1 as n, '0009 applied / demo accounts registered'::text as check_name,
         (to_regprocedure('private.reset_demo()') is not null)::text
         || ' / ' ||
         (select count(*)::text from private.demo_users) as value,
         'true / 0'::text as expected
  union all
  select 2, 'public.messages has a ride_id column',
         exists (select 1 from information_schema.columns
                 where table_schema = 'public' and table_name = 'messages'
                   and column_name = 'ride_id')::text,
         'false'
  union all
  select 3, 'columns used by the demo functions that do not exist',
         coalesce((select string_agg(u.s || '.' || u.t || '.' || u.c, ', '
                                     order by u.s, u.t, u.c)
                   from (values
                     ('public', 'rides', 'id'), ('public', 'rides', 'driver_id'),
                     ('public', 'rides', 'status'), ('public', 'rides', 'departure'),
                     ('public', 'rides', 'destination'), ('public', 'rides', 'origin_id'),
                     ('public', 'rides', 'origin_gov'), ('public', 'rides', 'destination_id'),
                     ('public', 'rides', 'destination_gov'), ('public', 'rides', 'departure_at'),
                     ('public', 'rides', 'est_duration_min'), ('public', 'rides', 'price_tnd'),
                     ('public', 'rides', 'seats_total'), ('public', 'rides', 'available_seats'),
                     ('public', 'rides', 'meeting_point'), ('public', 'rides', 'has_ac'),
                     ('public', 'rides', 'luggage'), ('public', 'rides', 'smoking_allowed'),
                     ('public', 'rides', 'pets_allowed'), ('public', 'rides', 'max_two_back'),
                     ('public', 'rides', 'is_daily'),
                     ('public', 'bookings', 'id'), ('public', 'bookings', 'ride_id'),
                     ('public', 'bookings', 'passenger_id'), ('public', 'bookings', 'status'),
                     ('public', 'bookings', 'seats'), ('public', 'bookings', 'created_at'),
                     ('public', 'bookings', 'cancelled_by'), ('public', 'bookings', 'cancel_reason_code'),
                     ('public', 'bookings', 'cancelled_at'),
                     ('public', 'conversations', 'id'), ('public', 'conversations', 'ride_id'),
                     ('public', 'conversations', 'passenger_id'), ('public', 'conversations', 'created_at'),
                     ('public', 'messages', 'id'), ('public', 'messages', 'conversation_id'),
                     ('public', 'messages', 'sender_id'), ('public', 'messages', 'content'),
                     ('public', 'messages', 'created_at'),
                     ('public', 'reports', 'reporter_id'), ('public', 'reports', 'reported_user_id'),
                     ('public', 'reports', 'ride_id'), ('public', 'reports', 'message_id'),
                     ('public', 'blocks', 'blocker_id'), ('public', 'blocks', 'blocked_id'),
                     ('public', 'users', 'id'), ('public', 'users', 'full_name'),
                     ('public', 'users', 'bio'), ('public', 'users', 'vehicle_model'),
                     ('public', 'users', 'vehicle_colour'), ('public', 'users', 'avatar_url'),
                     ('public', 'users', 'phone_number'),
                     ('public', 'user_contacts', 'user_id'),
                     ('public', 'vehicle_plates', 'user_id'),
                     ('public', 'user_account', 'user_id'), ('public', 'user_account', 'banned_at'),
                     ('public', 'user_account', 'ban_reason'),
                     ('auth', 'users', 'id'), ('auth', 'users', 'encrypted_password'),
                     ('auth', 'users', 'email'), ('auth', 'users', 'phone'),
                     ('auth', 'users', 'email_change'), ('auth', 'users', 'phone_change'),
                     ('auth', 'users', 'banned_until'),
                     ('auth', 'mfa_factors', 'user_id')
                   ) as u (s, t, c)
                   where not exists (select 1 from information_schema.columns ic
                                     where ic.table_schema = u.s and ic.table_name = u.t
                                       and ic.column_name = u.c)),
                  'none'),
         'none'
) checks
order by n;
