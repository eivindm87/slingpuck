-- Match finalization with Elo rating calculation

create or replace function public.finalize_match(
  room_id uuid,
  winner_id uuid
)
returns public.match_results
language plpgsql
security definer
set search_path = ''
as $$
declare
  match_result public.match_results;
  room public.rooms;
  host_rating numeric := 1500;
  guest_rating numeric := 1500;
  host_new_rating numeric;
  guest_new_rating numeric;
  host_expected numeric;
  guest_expected numeric;
  k_factor numeric := 32;
  host_score numeric;
  guest_score numeric;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;

  select * into room from public.rooms where id = room_id for update;
  if not found then
    raise exception 'Room not found';
  end if;

  if room.status != 'active' or room.winner_id is not null then
    raise exception 'Room is not active or already has a result';
  end if;

  if auth.uid() != room.host_id then
    raise exception 'Only the host can finalize the match';
  end if;

  if winner_id is null or (winner_id != room.host_id and winner_id != room.guest_id) then
    raise exception 'Invalid winner';
  end if;

  select rating into host_rating from public.player_ratings where user_id = room.host_id;
  if host_rating is null then host_rating := 1500; end if;

  if room.guest_id is not null then
    select rating into guest_rating from public.player_ratings where user_id = room.guest_id;
    if guest_rating is null then guest_rating := 1500; end if;
  end if;

  host_expected := 1.0 / (1.0 + power(10.0, (guest_rating - host_rating) / 400.0));
  guest_expected := 1.0 / (1.0 + power(10.0, (host_rating - guest_rating) / 400.0));

  if winner_id = room.host_id then
    host_score := 1.0;
    guest_score := 0.0;
  else
    host_score := 0.0;
    guest_score := 1.0;
  end if;

  host_new_rating := host_rating + k_factor * (host_score - host_expected);
  guest_new_rating := guest_rating + k_factor * (guest_score - guest_expected);

  host_new_rating := greatest(100, least(2900, host_new_rating));
  guest_new_rating := greatest(100, least(2900, guest_new_rating));

  update public.player_ratings 
  set rating = host_new_rating,
      games_played = games_played + 1,
      wins = wins + (host_score)::int
  where user_id = room.host_id;

  if room.guest_id is not null then
    update public.player_ratings 
    set rating = guest_new_rating,
        games_played = games_played + 1,
        wins = wins + (guest_score)::int
    where user_id = room.guest_id;
  end if;

  insert into public.match_results (
    room_id,
    host_id,
    guest_id,
    winner_id,
    host_rating_before,
    host_rating_after,
    guest_rating_before,
    guest_rating_after,
    duration_seconds,
    finalized_at
  ) values (
    room_id,
    room.host_id,
    room.guest_id,
    winner_id,
    host_rating,
    host_new_rating,
    case when room.guest_id is not null then guest_rating else null end,
    case when room.guest_id is not null then guest_new_rating else null end,
    extract(epoch from (now() - room.created_at))::int,
    now()
  )
  returning * into match_result;

  update public.rooms
  set status = 'finished', winner_id = winner_id
  where id = room_id;

  return match_result;
end;
$$;

grant execute on function public.finalize_match(uuid, uuid) to authenticated;
