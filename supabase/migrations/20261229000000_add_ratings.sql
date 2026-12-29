-- Add competitive ratings and match results tracking

create table public.player_ratings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  rating numeric not null default 1500
    check (rating > 0 and rating < 3000),
  games_played int not null default 0
    check (games_played >= 0),
  wins int not null default 0
    check (wins >= 0 and wins <= games_played),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.match_results (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  host_id uuid not null references public.profiles(id) on delete cascade,
  guest_id uuid references public.profiles(id) on delete cascade,
  winner_id uuid references public.profiles(id) on delete set null,
  host_rating_before numeric,
  host_rating_after numeric,
  guest_rating_before numeric,
  guest_rating_after numeric,
  duration_seconds int
    check (duration_seconds > 0),
  created_at timestamptz not null default now(),
  finalized_at timestamptz
);

alter table public.player_ratings enable row level security;
alter table public.match_results enable row level security;

create policy "Read own rating"
  on public.player_ratings for select
  to authenticated
  using (auth.uid() = user_id or exists (
    select 1 from public.profiles p where p.id = auth.uid()
  ));

create policy "Read match results for participants"
  on public.match_results for select
  to authenticated
  using (
    auth.uid() = host_id
    or auth.uid() = guest_id
    or exists (
      select 1 from public.profiles p where p.id = auth.uid()
    )
  );

create index player_ratings_user_idx on public.player_ratings(user_id);
create index player_ratings_rating_idx on public.player_ratings(rating desc);
create index match_results_host_idx on public.match_results(host_id);
create index match_results_guest_idx on public.match_results(guest_id);
create index match_results_created_idx on public.match_results(created_at desc);

create or replace function public.initialize_player_rating()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.player_ratings (user_id)
  values (new.id)
  on conflict (user_id) do nothing;
  return new;
end;
$$;

create trigger profiles_init_rating
  after insert on public.profiles
  for each row execute procedure public.initialize_player_rating();

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger player_ratings_updated
  before update on public.player_ratings
  for each row execute procedure public.touch_updated_at();

create trigger match_results_updated
  before update on public.match_results
  for each row execute procedure public.touch_updated_at();
