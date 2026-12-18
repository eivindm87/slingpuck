create extension if not exists pgcrypto;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null
    check (char_length(display_name) between 2 and 30),
  privacy_accepted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[A-Z0-9]{6}$'),
  host_id uuid not null references public.profiles(id) on delete cascade,
  guest_id uuid references public.profiles(id) on delete cascade,
  status text not null default 'waiting'
    check (status in ('waiting', 'active', 'finished', 'cancelled')),
  winner_id uuid references public.profiles(id) on delete set null,
  state jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (guest_id is null or guest_id <> host_id)
);

create table public.room_events (
  id bigint generated always as identity primary key,
  room_id uuid not null references public.rooms(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('launch')),
  payload jsonb not null
    check (
      jsonb_typeof(payload) = 'object'
      and jsonb_typeof(payload -> 'puck_id') = 'string'
      and jsonb_typeof(payload -> 'dx') = 'number'
      and jsonb_typeof(payload -> 'dy') = 'number'
      and abs((payload ->> 'dx')::numeric) <= 92
      and abs((payload ->> 'dy')::numeric) <= 92
    ),
  processed_at timestamptz,
  created_at timestamptz not null default now()
);

create index room_events_room_created_idx
  on public.room_events(room_id, created_at);
create index rooms_waiting_idx
  on public.rooms(status, created_at);

alter table public.profiles enable row level security;
alter table public.rooms enable row level security;
alter table public.room_events enable row level security;

create policy "Read own profile"
  on public.profiles for select
  to authenticated
  using (auth.uid() = id);

create policy "Update own profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

create policy "Read own rooms"
  on public.rooms for select
  to authenticated
  using (auth.uid() = host_id or auth.uid() = guest_id);

create policy "Host updates room state"
  on public.rooms for update
  to authenticated
  using (auth.uid() = host_id)
  with check (auth.uid() = host_id);

create policy "Players read room events"
  on public.room_events for select
  to authenticated
  using (
    exists (
      select 1 from public.rooms room
      where room.id = room_id
        and (room.host_id = auth.uid() or room.guest_id = auth.uid())
    )
  );

create policy "Players submit own events"
  on public.room_events for insert
  to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.rooms room
      where room.id = room_id
        and room.status = 'active'
        and (room.host_id = auth.uid() or room.guest_id = auth.uid())
    )
  );

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name, privacy_accepted_at)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''), 'Player'),
    (new.raw_user_meta_data ->> 'privacy_accepted_at')::timestamptz
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_updated
  before update on public.profiles
  for each row execute procedure public.touch_updated_at();

create trigger rooms_updated
  before update on public.rooms
  for each row execute procedure public.touch_updated_at();

create or replace function public.rate_limit_room_events()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (
    select count(*)
    from public.room_events
    where user_id = new.user_id
      and created_at > now() - interval '5 seconds'
  ) >= 12 then
    raise exception 'Too many shots. Wait a moment and try again.';
  end if;
  return new;
end;
$$;

create trigger room_event_rate_limit
  before insert on public.room_events
  for each row execute procedure public.rate_limit_room_events();

create or replace function public.create_room()
returns public.rooms
language plpgsql
security definer
set search_path = ''
as $$
declare
  result public.rooms;
  candidate text;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  perform pg_advisory_xact_lock(hashtext('sling-puck-room-management'));
  select * into result
  from public.rooms
  where status in ('waiting', 'active')
    and (host_id = auth.uid() or guest_id = auth.uid())
  order by updated_at desc
  for update
  limit 1;
  if found then
    return result;
  end if;

  loop
    candidate := upper(substr(md5(random()::text || clock_timestamp()::text), 1, 6));
    exit when not exists (select 1 from public.rooms where code = candidate);
  end loop;

  insert into public.rooms (code, host_id)
  values (candidate, auth.uid())
  returning * into result;
  return result;
end;
$$;

create or replace function public.join_room(room_code text)
returns public.rooms
language plpgsql
security definer
set search_path = ''
as $$
declare
  result public.rooms;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  perform pg_advisory_xact_lock(hashtext('sling-puck-room-management'));
  select * into result
  from public.rooms
  where code = upper(trim(room_code))
  for update;

  if not found then
    raise exception 'Room not found';
  end if;
  if result.host_id = auth.uid() then
    return result;
  end if;
  if exists (
    select 1 from public.rooms current_room
    where current_room.id <> result.id
      and current_room.status in ('waiting', 'active')
      and (
        current_room.host_id = auth.uid()
        or current_room.guest_id = auth.uid()
      )
  ) then
    raise exception 'Leave your current room first';
  end if;
  if result.status <> 'waiting' or result.guest_id is not null then
    raise exception 'Room is not available';
  end if;

  update public.rooms
  set guest_id = auth.uid(), status = 'active'
  where id = result.id
  returning * into result;
  return result;
end;
$$;

create or replace function public.quick_match()
returns public.rooms
language plpgsql
security definer
set search_path = ''
as $$
declare
  result public.rooms;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  perform pg_advisory_xact_lock(hashtext('sling-puck-room-management'));
  select * into result
  from public.rooms
  where status = 'waiting'
    and host_id <> auth.uid()
    and created_at > now() - interval '15 minutes'
  order by created_at
  for update skip locked
  limit 1;

  if found then
    update public.rooms
    set guest_id = auth.uid(), status = 'active'
    where id = result.id
    returning * into result;
  else
    select * into result from public.create_room();
  end if;
  return result;
end;
$$;

create or replace function public.leave_room(target_room_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  target public.rooms;
begin
  select * into target from public.rooms
  where id = target_room_id
    and (host_id = auth.uid() or guest_id = auth.uid())
  for update;

  if not found then
    raise exception 'Room not found';
  end if;

  update public.rooms
  set status = case when target.guest_id is null then 'cancelled' else 'finished' end,
      winner_id = case
        when target.guest_id is null then null
        when target.host_id = auth.uid() then target.guest_id
        else target.host_id
      end
  where id = target_room_id;
end;
$$;

create or replace function public.export_my_data()
returns jsonb
language sql
security definer
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'profile', (
      select to_jsonb(profile)
      from public.profiles profile
      where profile.id = auth.uid()
    ),
    'rooms', (
      select coalesce(
        jsonb_agg(jsonb_build_object(
          'id', room.id,
          'code', room.code,
          'role', case when room.host_id = auth.uid() then 'host' else 'guest' end,
          'status', room.status,
          'won', room.winner_id = auth.uid(),
          'created_at', room.created_at
        )),
        '[]'::jsonb
      )
      from public.rooms room
      where room.host_id = auth.uid() or room.guest_id = auth.uid()
    ),
    'events', (
      select coalesce(jsonb_agg(to_jsonb(event)), '[]'::jsonb)
      from public.room_events event
      where event.user_id = auth.uid()
    )
  );
$$;

create or replace function public.mark_room_event_processed(event_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.room_events event
  set processed_at = now()
  from public.rooms room
  where event.id = event_id
    and event.room_id = room.id
    and room.host_id = auth.uid()
    and event.processed_at is null;
end;
$$;

revoke all on public.rooms from anon;
revoke all on public.room_events from anon;
revoke all on public.profiles from anon;
grant select, update on public.profiles to authenticated;
grant select, update on public.rooms to authenticated;
grant select, insert on public.room_events to authenticated;
revoke all on function public.create_room() from public;
revoke all on function public.join_room(text) from public;
revoke all on function public.quick_match() from public;
revoke all on function public.leave_room(uuid) from public;
revoke all on function public.export_my_data() from public;
revoke all on function public.mark_room_event_processed(bigint) from public;
grant execute on function public.create_room() to authenticated;
grant execute on function public.join_room(text) to authenticated;
grant execute on function public.quick_match() to authenticated;
grant execute on function public.leave_room(uuid) to authenticated;
grant execute on function public.export_my_data() to authenticated;
grant execute on function public.mark_room_event_processed(bigint) to authenticated;

do $$
begin
  alter publication supabase_realtime add table public.rooms;
exception when duplicate_object then
  null;
end;
$$;

do $$
begin
  alter publication supabase_realtime add table public.room_events;
exception when duplicate_object then
  null;
end;
$$;
