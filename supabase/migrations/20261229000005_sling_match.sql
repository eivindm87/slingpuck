-- Complete a slingpuck match and update both ratings in one transaction.
create or replace function public.finalize_match(room_id uuid, winner_id uuid)
returns public.match_results
language plpgsql
security definer
set search_path = ''
as $$
declare
  target public.rooms;
  result public.match_results;
  host_rating numeric;
  guest_rating numeric;
  host_expected numeric;
  host_score numeric;
  host_next numeric;
  guest_next numeric;
begin
  select * into target from public.rooms where id = $1 for update;
  if not found or auth.uid() is null or target.host_id <> auth.uid() then
    raise exception 'Only the room host can finalize a match';
  end if;

  select * into result from public.match_results where match_results.room_id = $1;
  if found then
    if result.winner_id is distinct from $2 then
      raise exception 'Match already finalized with a different winner';
    end if;
    return result;
  end if;

  if target.status <> 'active' or target.guest_id is null or
     $2 is null or ($2 <> target.host_id and $2 <> target.guest_id) then
    raise exception 'Invalid match or winner';
  end if;
  if jsonb_typeof(target.state -> 'pucks') is distinct from 'array' then
    raise exception 'Match state has no pucks';
  end if;
  if jsonb_array_length(target.state -> 'pucks') <> 10 then
    raise exception 'Match state must contain ten pucks';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(target.state -> 'pucks') as item(puck)
    where jsonb_typeof(puck -> 'y') is distinct from 'number'
       or jsonb_typeof(puck -> 'radius') is distinct from 'number'
       or coalesce((puck ->> 'active')::boolean, false) = false
       or (puck ->> 'radius')::numeric <= 0
       or case
            when $2 = target.host_id
              then (puck ->> 'y')::numeric + (puck ->> 'radius')::numeric >= 310
            else (puck ->> 'y')::numeric - (puck ->> 'radius')::numeric <= 310
          end
  ) then
    raise exception 'The winning side has not cleared all pucks';
  end if;

  insert into public.player_ratings (user_id)
  values (target.host_id), (target.guest_id)
  on conflict (user_id) do nothing;
  perform 1 from public.player_ratings
    where user_id in (target.host_id, target.guest_id)
    order by user_id for update;
  select rating into host_rating from public.player_ratings
    where user_id = target.host_id;
  select rating into guest_rating from public.player_ratings
    where user_id = target.guest_id;
  host_expected := 1.0 / (1.0 + power(10.0, (guest_rating - host_rating) / 400.0));
  host_score := case when $2 = target.host_id then 1 else 0 end;
  host_next := greatest(100, least(2900, host_rating + 32 * (host_score - host_expected)));
  guest_next := greatest(100, least(2900, guest_rating + 32 * (host_expected - host_score)));

  update public.player_ratings
  set rating = host_next, games_played = games_played + 1,
      wins = wins + host_score::int
  where user_id = target.host_id;
  update public.player_ratings
  set rating = guest_next, games_played = games_played + 1,
      wins = wins + (1 - host_score)::int
  where user_id = target.guest_id;

  insert into public.match_results (
    room_id, host_id, guest_id, winner_id, host_rating_before,
    host_rating_after, guest_rating_before, guest_rating_after,
    duration_seconds, finalized_at
  ) values (
    target.id, target.host_id, target.guest_id, $2, host_rating,
    host_next, guest_rating, guest_next,
    greatest(1, extract(epoch from (now() - target.created_at))::int), now()
  ) returning * into result;
  update public.rooms set status = 'finished', winner_id = $2 where id = $1;
  return result;
end;
$$;

-- Only recover a room belonging to the caller, including a waiting room.
create or replace function public.get_active_room_for_user(user_id uuid)
returns public.rooms
language sql
security definer
set search_path = ''
as $$
  select * from public.rooms
  where $1 = auth.uid()
    and status in ('waiting', 'active')
    and (host_id = auth.uid() or guest_id = auth.uid())
  order by updated_at desc
  limit 1;
$$;

create or replace function public.get_unprocessed_events(room_id uuid)
returns table (
  id bigint, user_id uuid, kind text, payload jsonb, created_at timestamptz
)
language sql
security definer
set search_path = ''
as $$
  select e.id, e.user_id, e.kind, e.payload, e.created_at
  from public.room_events e
  join public.rooms r on e.room_id = r.id
  where e.room_id = $1
    and (r.host_id = auth.uid() or r.guest_id = auth.uid())
    and e.processed_at is null
  order by e.id;
$$;
