-- SureSeat · query 15: ROLLBACK of migration 0007. WRITES.
-- Run it only if 0007 breaks something and I (Claude) or you decide to undo
-- it. One transaction: if a statement fails, nothing changes.
--
-- Before running it, if the photo bucket was set up
-- (docs/setup/avatars-storage.md): in the dashboard, Storage → Policies,
-- delete the four "avatars: …" policies (they call private.is_banned, which
-- step 3 drops: with them in place this rollback fails and changes nothing).
-- The 'avatars' bucket itself can stay, or be emptied and deleted there too.
--
-- What it does, in order:
--   1. Drops 0007's triggers.
--   2. Puts back 0002's handle_new_user and 0006's rate_limit,
--      ride_contacts and export_my_data (bodies copied from those files).
--   3. Drops ride_driver_plate(), the tables user_account, blocks, reports
--      and vehicle_plates (their rows are lost: terms records, bans,
--      blocks, reports, plates), the helper functions, and the columns
--      users.bio, vehicle_model, vehicle_colour (their text is lost).

begin;

-- ── 1. Triggers ──────────────────────────────────────────────────────────────
drop trigger a_refuse_banned on public.rides;
drop trigger a_refuse_banned on public.bookings;
drop trigger a_refuse_banned on public.conversations;
drop trigger a_refuse_banned on public.messages;
drop trigger a_refuse_banned on public.users;
drop trigger a_refuse_banned on public.user_contacts;
drop trigger b_refuse_blocked on public.bookings;
drop trigger b_refuse_blocked on public.conversations;
drop trigger b_refuse_blocked on public.messages;
-- (reports' and vehicle_plates' triggers go with their tables.)

-- ── 2. Functions as before 0007 ──────────────────────────────────────────────
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.users (id, full_name)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
             split_part(new.email, '@', 1))
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

create or replace function private.rate_limit()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_count integer;
  v_max integer;
begin
  if v_uid is null then
    return new;
  end if;
  case tg_table_name
    when 'rides' then
      v_max := 10;
      select count(*) into v_count from public.rides
      where driver_id = v_uid and created_at > now() - interval '24 hours';
    when 'bookings' then
      v_max := 20;
      select count(*) into v_count from public.bookings
      where passenger_id = v_uid and created_at > now() - interval '1 hour';
    when 'conversations' then
      v_max := 20;
      select count(*) into v_count from public.conversations c
      where c.created_at > now() - interval '24 hours'
        and (c.passenger_id = v_uid
             or exists (select 1 from public.rides r
                        where r.id = c.ride_id and r.driver_id = v_uid));
    when 'messages' then
      v_max := 30;
      select count(*) into v_count from public.messages
      where sender_id = v_uid and created_at > now() - interval '1 minute';
  end case;
  if v_count >= v_max then
    raise exception 'rate_limited' using errcode = 'SS006', hint = tg_table_name;
  end if;
  return new;
end;
$$;

create or replace function public.ride_contacts(p_ride_id uuid)
returns table (user_id uuid, phone text)
language sql stable security definer
set search_path = ''
as $$
  select c.user_id, c.phone
  from public.rides r
  join public.bookings b
    on b.ride_id = r.id and b.status in ('accepted', 'completed')
  join public.user_contacts c
    on c.user_id = case when r.driver_id = auth.uid() then b.passenger_id
                        else r.driver_id end
  where r.id = p_ride_id
    and r.status in ('scheduled', 'completed')
    and (r.driver_id = auth.uid() or b.passenger_id = auth.uid())
$$;

create or replace function public.export_my_data()
returns jsonb
language sql stable security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'format', 'sureseat-export-1',
    'exported_at', now(),
    'account', (select jsonb_build_object('id', a.id, 'email', a.email,
                                          'created_at', a.created_at,
                                          'last_sign_in_at', a.last_sign_in_at)
                from auth.users a where a.id = auth.uid()),
    'profile', (select to_jsonb(u) - 'phone_number'
                from public.users u where u.id = auth.uid()),
    'phone', (select to_jsonb(c) from public.user_contacts c
              where c.user_id = auth.uid()),
    'rides_as_driver', coalesce((select jsonb_agg(to_jsonb(r) - 'driver_rating' - 'avatar_color'
                                                  order by r.departure_at)
                                 from public.rides r where r.driver_id = auth.uid()), '[]'),
    'bookings', coalesce((select jsonb_agg(to_jsonb(b) order by b.created_at)
                          from public.bookings b where b.passenger_id = auth.uid()), '[]'),
    'conversations', coalesce((select jsonb_agg(to_jsonb(c) order by c.created_at)
                               from public.conversations c
                               where c.passenger_id = auth.uid()
                                  or exists (select 1 from public.rides r
                                             where r.id = c.ride_id
                                               and r.driver_id = auth.uid())), '[]'),
    'messages_sent', coalesce((select jsonb_agg(jsonb_build_object(
                                 'id', m.id, 'conversation_id', m.conversation_id,
                                 'content', m.content, 'created_at', m.created_at)
                                 order by m.created_at)
                               from public.messages m where m.sender_id = auth.uid()), '[]')
  )
  where auth.uid() is not null
$$;

-- ── 3. New objects ───────────────────────────────────────────────────────────
drop function public.ride_driver_plate(uuid);
drop table public.reports;
drop table public.blocks;
drop table public.vehicle_plates;
drop table public.user_account;
drop function private.reports_before_insert();
drop function private.refuse_blocked();
drop function private.conversation_blocked(uuid);
drop function private.ride_driver(uuid);
drop function private.blocked_between(uuid, uuid);
drop function private.refuse_banned();
drop function private.is_banned(uuid);
alter table public.users
  drop column bio,
  drop column vehicle_model,
  drop column vehicle_colour;

commit;

-- Read-only check: 0 expected in both columns.
select (select count(*) from pg_class
        where relnamespace = 'public'::regnamespace
          and relname in ('user_account', 'blocks', 'reports', 'vehicle_plates')) as tables_left,
       (select count(*) from pg_trigger
        where not tgisinternal and tgname in ('a_refuse_banned', 'b_refuse_blocked')) as triggers_left;
