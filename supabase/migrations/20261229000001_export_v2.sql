-- Enhanced data export function

create or replace function public.export_my_data_v2()
returns jsonb
language sql
security definer
stable
set search_path = ''
as $$
  select jsonb_build_object(
    'export_version', '1.0',
    'exported_at', now()::text,
    'profile', (
      select jsonb_build_object(
        'id', p.id,
        'display_name', p.display_name,
        'created_at', p.created_at,
        'updated_at', p.updated_at
      )
      from public.profiles p
      where p.id = auth.uid()
    ),
    'ratings', (
      select jsonb_build_object(
        'current_rating', coalesce((
          select rating from public.player_ratings 
          where user_id = auth.uid()
        ), 1500),
        'games_played', coalesce((
          select games_played from public.player_ratings 
          where user_id = auth.uid()
        ), 0),
        'wins', coalesce((
          select wins from public.player_ratings 
          where user_id = auth.uid()
        ), 0)
      )
    ),
    'match_history', (
      select coalesce(
        jsonb_agg(jsonb_build_object(
          'id', m.id,
          'room_code', r.code,
          'role', case when m.host_id = auth.uid() then 'host' else 'guest' end,
          'opponent_id', case when m.host_id = auth.uid() then m.guest_id else m.host_id end,
          'won', m.winner_id = auth.uid(),
          'your_rating_before', case when m.host_id = auth.uid() 
            then m.host_rating_before else m.guest_rating_before end,
          'your_rating_after', case when m.host_id = auth.uid() 
            then m.host_rating_after else m.guest_rating_after end,
          'duration_seconds', m.duration_seconds,
          'completed_at', r.updated_at
        ) order by r.updated_at desc),
        '[]'::jsonb
      )
      from public.match_results m
      join public.rooms r on m.room_id = r.id
      where m.host_id = auth.uid() or m.guest_id = auth.uid()
    ),
    'raw_events', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id', e.id,
        'kind', e.kind,
        'created_at', e.created_at
      ) order by e.created_at desc), '[]'::jsonb)
      from public.room_events e
      where e.user_id = auth.uid()
    )
  );
$$;

grant execute on function public.export_my_data_v2() to authenticated;
