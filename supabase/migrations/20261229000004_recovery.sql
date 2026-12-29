-- Improve match recovery and reconnection

create or replace function public.get_active_room_for_user(user_id uuid)
returns public.rooms
language sql
security definer
set search_path = ''
as $$
  select * from public.rooms
  where status = 'active'
    and (host_id = user_id or guest_id = user_id)
  order by updated_at desc
  limit 1;
$$;

create or replace function public.get_match_state(room_id uuid)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select state from public.rooms
  where id = room_id
    and (host_id = auth.uid() or guest_id = auth.uid());
$$;

create or replace function public.get_unprocessed_events(room_id uuid)
returns table (
  id bigint,
  user_id uuid,
  kind text,
  payload jsonb,
  created_at timestamptz
)
language sql
security definer
set search_path = ''
as $$
  select e.id, e.user_id, e.kind, e.payload, e.created_at
  from public.room_events e
  join public.rooms r on e.room_id = r.id
  where e.room_id = room_id
    and (r.host_id = auth.uid() or r.guest_id = auth.uid())
    and e.processed_at is null
  order by e.id;
$$;

grant execute on function public.get_active_room_for_user(uuid) to authenticated;
grant execute on function public.get_match_state(uuid) to authenticated;
grant execute on function public.get_unprocessed_events(uuid) to authenticated;
