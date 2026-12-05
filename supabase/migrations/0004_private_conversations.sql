-- ─────────────────────────────────────────────────────────────────────────────
-- SureSeat: 0004 private conversations.   STATUS: APPLIED 2026-11-17 (v2, SQL Editor)
--   Result: threads 0, messages_in_threads 0, messages_archived 4 (old test
--   messages, all driver-only, now in public.messages_legacy).
--
-- Replaces the shared chat per ride with private 1-to-1 conversations:
-- one thread per (ride, passenger), visible only to that passenger and the
-- ride's driver. Any signed-in user can start a thread with the driver of a
-- ride (even before booking); the driver can start one with anyone who booked
-- their ride; nobody else can read or write in it.
--
-- Existing messages go to their thread (step 3). Those that cannot be placed
-- are moved to the archive table public.messages_legacy, readable only from
-- the dashboard (v2: v1 aborted on 4 such messages, old test messages).
--
-- Destructive statements (all part of replacing the old chat model):
--   • DELETE of the unplaceable messages from messages, in the same statement
--     that inserts them into messages_legacy (step 3d)
--   • DROP POLICY x2 on messages: the shared-chat policies from 0001
--   • DROP INDEX messages_ride_id_created_at_idx: replaced by a conversation index
--   • ALTER TABLE messages DROP COLUMN ride_id: the conversation carries the ride
-- No message is lost: each one ends up in a thread or in the archive.
--
-- One transaction: if any statement fails, nothing changes. The last SELECT
-- (after COMMIT, read-only) shows where the messages went.
-- ─────────────────────────────────────────────────────────────────────────────

begin;

-- ── 1. Conversations: one per (ride, passenger) ─────────────────────────────
create table public.conversations (
  id           uuid primary key default gen_random_uuid(),
  ride_id      uuid not null references public.rides (id) on delete cascade,
  passenger_id uuid not null default auth.uid()
                 references public.users (id) on delete cascade,
  created_at   timestamptz not null default now(),
  constraint conversations_ride_passenger_key unique (ride_id, passenger_id)
);
-- Lookups by ride use the unique index; lookups by passenger use this one.
create index conversations_passenger_id_idx on public.conversations (passenger_id);

-- ── 2. Messages point to a conversation ─────────────────────────────────────
alter table public.messages
  add column conversation_id uuid
  references public.conversations (id) on delete cascade;

-- ── 3. Move the existing messages into conversations ────────────────────────
-- 3a. One conversation per (ride, passenger who wrote in that ride's chat).
insert into public.conversations (ride_id, passenger_id, created_at)
select m.ride_id, m.sender_id, min(m.created_at)
from public.messages m
join public.rides r on r.id = m.ride_id
where m.sender_id <> r.driver_id
group by m.ride_id, m.sender_id;

-- 3b. Each passenger message goes to its author's conversation.
update public.messages m
set conversation_id = c.id
from public.conversations c
where c.ride_id = m.ride_id
  and c.passenger_id = m.sender_id;

-- 3c. A driver message goes to the ride's conversation when the ride has
--     exactly one: the driver can only have been answering that passenger.
update public.messages m
set conversation_id = c.id
from public.rides r, public.conversations c
where r.id = m.ride_id
  and m.sender_id = r.driver_id
  and c.ride_id = m.ride_id
  and m.conversation_id is null
  and (select count(*) from public.conversations c2 where c2.ride_id = m.ride_id) = 1;

-- 3d. Archive the messages that could not be placed (a driver message on a
--     ride with no thread, or with several). They are moved, not deleted:
--     same columns plus the old ride_id. RLS on and no policy, and no grant
--     for anon/authenticated: only the dashboard (postgres/service_role) can
--     read them. No foreign keys, so the archive never blocks deleting a
--     ride or an account.
create table public.messages_legacy (
  id              uuid primary key,
  ride_id         uuid not null,         -- the ride's chat it was written in
  sender_id       uuid not null,
  content         text not null,
  created_at      timestamptz not null,
  conversation_id uuid                   -- null: it had no thread
);
alter table public.messages_legacy enable row level security;
revoke all on public.messages_legacy from anon, authenticated;

-- One statement moves them: rows deleted from messages are exactly the rows
-- inserted into the archive.
with moved as (
  delete from public.messages
  where conversation_id is null
  returning id, ride_id, sender_id, content, created_at
)
insert into public.messages_legacy (id, ride_id, sender_id, content, created_at)
select id, ride_id, sender_id, content, created_at
from moved;

-- 3e. Safety net: abort everything if any message is still without a thread.
do $$
declare
  left_over integer;
begin
  select count(*) into left_over from public.messages where conversation_id is null;
  if left_over > 0 then
    raise exception '0004 aborted: % message(s) still without a conversation',
      left_over;
  end if;
end $$;

-- ── 4. Finalise messages ────────────────────────────────────────────────────
drop policy "messages: signed-in users read ride threads" on public.messages;
drop policy "messages: send as yourself" on public.messages;
drop index public.messages_ride_id_created_at_idx;

alter table public.messages alter column conversation_id set not null;
alter table public.messages drop column ride_id;
create index messages_conversation_created_idx
  on public.messages (conversation_id, created_at);

-- ── 5. Row level security ───────────────────────────────────────────────────
alter table public.conversations enable row level security;  -- (ensure_rls also does it)
revoke all on public.conversations from anon, authenticated;
grant select, insert on public.conversations to authenticated;

-- The passenger and the ride's driver see the conversation.
create policy "conversations: passenger or driver reads"
  on public.conversations for select to authenticated
  using (
    passenger_id = (select auth.uid())
    or exists (select 1 from public.rides r
               where r.id = conversations.ride_id
                 and r.driver_id = (select auth.uid()))
  );

-- Who may open a thread:
--   • any signed-in user, their own thread with the driver of someone else's
--     ride (no booking needed, e.g. to ask a question);
--   • the driver, a thread with someone who has a booking on their ride
--     (the "Écrire" shortcut on a booking request).
create policy "conversations: passenger or driver starts one"
  on public.conversations for insert to authenticated
  with check (
    (
      passenger_id = (select auth.uid())
      and exists (select 1 from public.rides r
                  where r.id = conversations.ride_id
                    and r.driver_id is distinct from (select auth.uid()))
    )
    or
    (
      exists (select 1 from public.rides r
              where r.id = conversations.ride_id
                and r.driver_id = (select auth.uid()))
      and exists (select 1 from public.bookings b
                  where b.ride_id = conversations.ride_id
                    and b.passenger_id = conversations.passenger_id)
    )
  );

-- Messages: only the two members of the conversation read and write.
create policy "messages: conversation members read"
  on public.messages for select to authenticated
  using (
    exists (select 1
            from public.conversations c
            join public.rides r on r.id = c.ride_id
            where c.id = messages.conversation_id
              and (c.passenger_id = (select auth.uid())
                   or r.driver_id = (select auth.uid())))
  );

create policy "messages: conversation members send"
  on public.messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and exists (select 1
                from public.conversations c
                join public.rides r on r.id = c.ride_id
                where c.id = messages.conversation_id
                  and (c.passenger_id = (select auth.uid())
                       or r.driver_id = (select auth.uid())))
  );

-- (No UPDATE/DELETE policies: conversations and messages disappear only with
--  their ride, through ON DELETE CASCADE.)

-- ── 6. Realtime: a driver's conversation list updates live ──────────────────
alter publication supabase_realtime add table public.conversations;

commit;

-- Read-only summary of the result.
select (select count(*) from public.conversations)   as threads,
       (select count(*) from public.messages)        as messages_in_threads,
       (select count(*) from public.messages_legacy) as messages_archived;


-- ─────────────────────────────────────────────────────────────────────────────
-- Verification (read-only, after applying):
--   select count(*) from public.messages where conversation_id is null;  -- 0
--   select policyname, cmd from pg_policies
--   where tablename in ('conversations', 'messages') order by tablename, policyname;
--   select tablename from pg_publication_tables where pubname = 'supabase_realtime';
--
-- Rollback (only if something breaks; restores the shared-chat model):
--   alter table public.messages add column ride_id uuid
--     references public.rides (id) on delete cascade;
--   update public.messages m set ride_id = c.ride_id
--     from public.conversations c where c.id = m.conversation_id;
--   alter table public.messages alter column conversation_id drop not null;
--   insert into public.messages (id, ride_id, sender_id, content, created_at)
--     select id, ride_id, sender_id, content, created_at from public.messages_legacy;
--   then re-create the two policies from 0001 and drop the 0004 ones.
-- ─────────────────────────────────────────────────────────────────────────────
