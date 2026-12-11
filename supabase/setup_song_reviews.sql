create table if not exists public.song_reviews (
  id uuid primary key default gen_random_uuid(),
  song_id integer not null references public.songs(song_id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  username text not null,
  reviewer_name text not null,
  rating integer not null check (rating between 1 and 5),
  comment text not null check (
    char_length(btrim(comment)) between 1 and 1000
  ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint song_reviews_one_per_user_per_song unique (song_id, user_id)
);

alter table public.song_reviews
add column if not exists username text not null default 'Pengguna';

alter table public.song_reviews
add column if not exists reviewer_name text not null default 'Pengguna';

alter table public.song_reviews enable row level security;

grant select, insert, update, delete
on table public.song_reviews to authenticated;

drop policy if exists "song_reviews_read_authenticated"
on public.song_reviews;
create policy "song_reviews_read_authenticated"
on public.song_reviews
for select
to authenticated
using (true);

drop policy if exists "song_reviews_insert_own"
on public.song_reviews;
create policy "song_reviews_insert_own"
on public.song_reviews
for insert
to authenticated
with check ((select auth.uid()) = user_id);

drop policy if exists "song_reviews_update_own"
on public.song_reviews;
create policy "song_reviews_update_own"
on public.song_reviews
for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

drop policy if exists "song_reviews_delete_own"
on public.song_reviews;
create policy "song_reviews_delete_own"
on public.song_reviews
for delete
to authenticated
using ((select auth.uid()) = user_id);

notify pgrst, 'reload schema';
