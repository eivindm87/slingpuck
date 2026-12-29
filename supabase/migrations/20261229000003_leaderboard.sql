-- Leaderboard function

create or replace function public.get_leaderboard(limit_count int default 50)
returns table (
  rank int,
  user_id uuid,
  display_name text,
  rating numeric,
  games_played int,
  wins int
)
language sql
security definer
set search_path = ''
as $$
  select
    (row_number() over (order by pr.rating desc))::int as rank,
    pr.user_id,
    p.display_name,
    pr.rating,
    pr.games_played,
    pr.wins
  from public.player_ratings pr
  join public.profiles p on pr.user_id = p.id
  where pr.games_played > 0
  order by pr.rating desc
  limit limit_count;
$$;

grant execute on function public.get_leaderboard(int) to authenticated;
