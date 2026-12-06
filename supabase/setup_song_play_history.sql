alter table public.song_plays enable row level security;

grant delete on table public.song_plays to authenticated;

drop policy if exists "opentune_song_plays_delete_own" on public.song_plays;
create policy "opentune_song_plays_delete_own"
on public.song_plays
for delete
to authenticated
using ((select auth.uid()) = user_id);

select has_table_privilege(
  'authenticated',
  'public.song_plays',
  'DELETE'
) as authenticated_can_delete_song_plays;
