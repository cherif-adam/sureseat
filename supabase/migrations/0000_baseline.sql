-- ─────────────────────────────────────────────────────────────────────────────
-- SureSeat: 0000 baseline. The live schema as it existed on 2026-11-16.
--
-- Captured from the live project (eu-west-3), PostgreSQL 17.6.
-- Captured read-only with supabase/queries/01_baseline_capture.sql, run in the
-- Supabase SQL Editor. Contents are reproduced as returned by
-- pg_get_*def(); only the schema prefix in REFERENCES was added.
--
-- THIS FILE DOCUMENTS EXISTING STATE. DO NOT RUN IT AGAINST THE LIVE PROJECT:
-- every object below already exists there. Later changes go in 0001, 0002, …
--
-- This state had known problems, fixed by the migrations that follow. The most
-- important one: RLS is DISABLED on all 4 tables while anon has full CRUD.
-- ─────────────────────────────────────────────────────────────────────────────


-- ═════════════════════════════════════════════════════════════════════════════
-- Extensions (installed and managed by Supabase; listed for reference)
-- ═════════════════════════════════════════════════════════════════════════════
-- extension pg_stat_statements 1.11 (schema extensions)
-- extension pgcrypto 1.3 (schema extensions)
-- extension plpgsql 1.0 (schema pg_catalog)
-- extension supabase_vault 0.3.1 (schema vault)
-- extension uuid-ossp 1.1 (schema extensions)
--
-- No enum types, sequences or views in schema public.


-- ═════════════════════════════════════════════════════════════════════════════
-- Tables
-- ═════════════════════════════════════════════════════════════════════════════

create table public.bookings (
  id uuid default gen_random_uuid() not null,
  ride_id uuid,
  passenger_id uuid,
  status text default 'pending'::text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

create table public.messages (
  id uuid default gen_random_uuid() not null,
  ride_id uuid not null,
  sender_id uuid not null,
  content text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

create table public.rides (
  id uuid default gen_random_uuid() not null,
  driver_id uuid,
  driver_name text not null,
  driver_initials text not null,
  departure text not null,
  destination text not null,
  "time" text not null,
  price text not null,
  available_seats integer not null,
  driver_rating numeric default 5.0,
  avatar_color text,
  is_daily boolean default false,
  description text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  ride_date date not null
);

create table public.users (
  id uuid not null,
  full_name text not null,
  phone_number text,
  avatar_url text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);


-- ═════════════════════════════════════════════════════════════════════════════
-- Primary keys and checks
-- ═════════════════════════════════════════════════════════════════════════════

alter table only public.bookings add constraint bookings_pkey PRIMARY KEY (id);
alter table only public.messages add constraint messages_pkey PRIMARY KEY (id);
alter table only public.rides add constraint check_seats CHECK (((available_seats >= 1) AND (available_seats <= 8)));
alter table only public.rides add constraint rides_pkey PRIMARY KEY (id);
alter table only public.users add constraint users_pkey PRIMARY KEY (id);


-- ═════════════════════════════════════════════════════════════════════════════
-- Foreign keys (only messages.ride_id cascades)
-- ═════════════════════════════════════════════════════════════════════════════

alter table only public.bookings add constraint bookings_passenger_id_fkey FOREIGN KEY (passenger_id) REFERENCES public.users(id);
alter table only public.bookings add constraint bookings_ride_id_fkey FOREIGN KEY (ride_id) REFERENCES public.rides(id);
alter table only public.messages add constraint messages_ride_id_fkey FOREIGN KEY (ride_id) REFERENCES public.rides(id) ON DELETE CASCADE;
alter table only public.messages add constraint messages_sender_id_fkey FOREIGN KEY (sender_id) REFERENCES public.users(id);
alter table only public.rides add constraint rides_driver_id_fkey FOREIGN KEY (driver_id) REFERENCES public.users(id);
alter table only public.users add constraint users_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id);


-- ═════════════════════════════════════════════════════════════════════════════
-- Indexes (besides the primary keys)
-- ═════════════════════════════════════════════════════════════════════════════

CREATE INDEX idx_rides_date ON public.rides USING btree (ride_date);


-- ═════════════════════════════════════════════════════════════════════════════
-- Functions
-- Supabase's "auto-enable RLS on new tables" helper, fired by the event trigger
-- ensure_rls below. It only affects tables created AFTER it was installed.
-- ═════════════════════════════════════════════════════════════════════════════

CREATE OR REPLACE FUNCTION public.rls_auto_enable()
 RETURNS event_trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE
  cmd record;
BEGIN
  FOR cmd IN
    SELECT *
    FROM pg_event_trigger_ddl_commands()
    WHERE command_tag IN ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
      AND object_type IN ('table','partitioned table')
  LOOP
     IF cmd.schema_name IS NOT NULL AND cmd.schema_name IN ('public') AND cmd.schema_name NOT IN ('pg_catalog','information_schema') AND cmd.schema_name NOT LIKE 'pg_toast%' AND cmd.schema_name NOT LIKE 'pg_temp%' THEN
      BEGIN
        EXECUTE format('alter table if exists %s enable row level security', cmd.object_identity);
        RAISE LOG 'rls_auto_enable: enabled RLS on %', cmd.object_identity;
      EXCEPTION
        WHEN OTHERS THEN
          RAISE LOG 'rls_auto_enable: failed to enable RLS on %', cmd.object_identity;
      END;
     ELSE
        RAISE LOG 'rls_auto_enable: skip % (either system schema or not in enforced list: %.)', cmd.object_identity, cmd.schema_name;
     END IF;
  END LOOP;
END;
$function$
;


-- ═════════════════════════════════════════════════════════════════════════════
-- Triggers
-- None on public tables, and none on auth.users: profile rows in public.users
-- are inserted by the app itself after sign-up.
--
-- Event triggers (created by the platform; CREATE EVENT TRIGGER needs a
-- superuser, so they are documented here, not re-created):
--   create event trigger ensure_rls on ddl_command_end
--     when tag in ('CREATE TABLE', 'CREATE TABLE AS', 'SELECT INTO')
--     execute function rls_auto_enable;                         -- enabled
--   issue_graphql_placeholder, issue_pg_cron_access, issue_pg_graphql_access,
--   issue_pg_net_access, pgrst_ddl_watch, pgrst_drop_watch      -- Supabase internals
-- ═════════════════════════════════════════════════════════════════════════════


-- ═════════════════════════════════════════════════════════════════════════════
-- Row level security: DISABLED on every table, and no policies exist
-- (none in schema public, none in schema storage).
-- ═════════════════════════════════════════════════════════════════════════════
-- RLS DISABLED on public.bookings
-- RLS DISABLED on public.messages
-- RLS DISABLED on public.rides
-- RLS DISABLED on public.users


-- ═════════════════════════════════════════════════════════════════════════════
-- Privileges (as granted today, inherited from Supabase's default privileges)
-- ═════════════════════════════════════════════════════════════════════════════

grant delete, insert, maintain, references, select, trigger, truncate, update on table public.bookings to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.bookings to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.bookings to postgres;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.bookings to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.messages to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.messages to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.messages to postgres;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.messages to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.rides to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.rides to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.rides to postgres;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.rides to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.users to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.users to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.users to postgres;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.users to service_role;

grant execute on function public.rls_auto_enable() to anon;
grant execute on function public.rls_auto_enable() to authenticated;
grant execute on function public.rls_auto_enable() to postgres;
grant execute on function public.rls_auto_enable() to public;
grant execute on function public.rls_auto_enable() to service_role;

-- Default privileges in schema public (why every new object is open to anon):
-- role postgres, sequences:       {postgres=rwU/postgres,anon=rwU/postgres,authenticated=rwU/postgres,service_role=rwU/postgres}
-- role postgres, functions:       {postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/postgres}
-- role postgres, tables:          {postgres=arwdDxtm/postgres,anon=arwdDxtm/postgres,authenticated=arwdDxtm/postgres,service_role=arwdDxtm/postgres}
-- role supabase_admin, sequences: {postgres=rwU/supabase_admin,anon=rwU/supabase_admin,authenticated=rwU/supabase_admin,service_role=rwU/supabase_admin}
-- role supabase_admin, functions: {postgres=X/supabase_admin,anon=X/supabase_admin,authenticated=X/supabase_admin,service_role=X/supabase_admin}
-- role supabase_admin, tables:    {postgres=arwdDxtm/supabase_admin,anon=arwdDxtm/supabase_admin,authenticated=arwdDxtm/supabase_admin,service_role=arwdDxtm/supabase_admin}


-- ═════════════════════════════════════════════════════════════════════════════
-- Realtime
-- Only messages is published. bookings is NOT, although the app streams it.
-- (supabase_realtime_messages_publication holds Supabase's own partitions
--  realtime.messages_2026_05_02 … _07; platform-managed, not ours.)
-- ═════════════════════════════════════════════════════════════════════════════

alter publication supabase_realtime add table public.messages;


-- ═════════════════════════════════════════════════════════════════════════════
-- Storage: 0 buckets, no storage policies.
--
-- Row counts on 2026-11-16 (for reference, no data captured):
--   auth.users = 5, public.users = 5, public.rides = 4, public.bookings = 1,
--   public.messages = 4, storage.objects = 0
-- ═════════════════════════════════════════════════════════════════════════════
