create or replace function public.is_current_user_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.users
    where user_id = (select auth.uid())
      and lower(role::text) = 'admin'
  );
$$;

revoke all on function public.is_current_user_admin() from public;
grant execute on function public.is_current_user_admin() to authenticated;

grant select on table public.users to authenticated;
grant select, insert, update, delete on table public.songs, public.albums
  to authenticated;
grant select, insert, update, delete on table public.artists to authenticated;
grant select, update, delete on table public.genres to authenticated;
revoke insert on table public.genres from authenticated;

alter table public.users enable row level security;
alter table public.songs enable row level security;
alter table public.albums enable row level security;
alter table public.artists enable row level security;
alter table public.genres enable row level security;

drop policy if exists "opentune_users_select_admin_or_self" on public.users;
create policy "opentune_users_select_admin_or_self"
  on public.users
  for select
  to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  );
drop policy if exists "opentune_users_select_admin_or_self_guard"
  on public.users;
create policy "opentune_users_select_admin_or_self_guard"
  on public.users
  as restrictive
  for select
  to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  );

drop policy if exists "opentune_songs_select_authenticated" on public.songs;
create policy "opentune_songs_select_authenticated"
  on public.songs
  for select
  to authenticated
  using ((select auth.uid()) is not null);
drop policy if exists "opentune_songs_select_authenticated_guard"
  on public.songs;
create policy "opentune_songs_select_authenticated_guard"
  on public.songs
  as restrictive
  for select
  to authenticated
  using ((select auth.uid()) is not null);
drop policy if exists "opentune_songs_insert_owner" on public.songs;
create policy "opentune_songs_insert_owner"
  on public.songs
  for insert
  to authenticated
  with check (user_id = (select auth.uid()));
drop policy if exists "opentune_songs_insert_owner_guard" on public.songs;
create policy "opentune_songs_insert_owner_guard"
  on public.songs
  as restrictive
  for insert
  to authenticated
  with check (user_id = (select auth.uid()));
drop policy if exists "opentune_songs_update_owner_or_admin" on public.songs;
create policy "opentune_songs_update_owner_or_admin"
  on public.songs
  for update
  to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  )
  with check (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  );
drop policy if exists "opentune_songs_update_owner_or_admin_guard"
  on public.songs;
create policy "opentune_songs_update_owner_or_admin_guard"
  on public.songs
  as restrictive
  for update
  to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  )
  with check (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  );
drop policy if exists "opentune_songs_delete_owner" on public.songs;
create policy "opentune_songs_delete_owner"
  on public.songs
  for delete
  to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  );
drop policy if exists "opentune_songs_delete_owner_guard" on public.songs;
create policy "opentune_songs_delete_owner_guard"
  on public.songs
  as restrictive
  for delete
  to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  );

drop policy if exists "opentune_albums_select_authenticated" on public.albums;
create policy "opentune_albums_select_authenticated"
  on public.albums
  for select
  to authenticated
  using ((select auth.uid()) is not null);
drop policy if exists "opentune_albums_select_authenticated_guard"
  on public.albums;
create policy "opentune_albums_select_authenticated_guard"
  on public.albums
  as restrictive
  for select
  to authenticated
  using ((select auth.uid()) is not null);
drop policy if exists "opentune_albums_insert_owner" on public.albums;
create policy "opentune_albums_insert_owner"
  on public.albums
  for insert
  to authenticated
  with check (user_id = (select auth.uid()));
drop policy if exists "opentune_albums_insert_owner_guard" on public.albums;
create policy "opentune_albums_insert_owner_guard"
  on public.albums
  as restrictive
  for insert
  to authenticated
  with check (user_id = (select auth.uid()));
drop policy if exists "opentune_albums_update_owner_or_admin" on public.albums;
create policy "opentune_albums_update_owner_or_admin"
  on public.albums
  for update
  to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  )
  with check (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  );
drop policy if exists "opentune_albums_update_owner_or_admin_guard"
  on public.albums;
create policy "opentune_albums_update_owner_or_admin_guard"
  on public.albums
  as restrictive
  for update
  to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  )
  with check (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  );
drop policy if exists "opentune_albums_delete_owner" on public.albums;
create policy "opentune_albums_delete_owner"
  on public.albums
  for delete
  to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  );
drop policy if exists "opentune_albums_delete_owner_guard" on public.albums;
create policy "opentune_albums_delete_owner_guard"
  on public.albums
  as restrictive
  for delete
  to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.is_current_user_admin())
  );

drop policy if exists "opentune_artists_select_authenticated" on public.artists;
create policy "opentune_artists_select_authenticated"
  on public.artists
  for select
  to authenticated
  using ((select auth.uid()) is not null);
drop policy if exists "opentune_artists_select_authenticated_guard"
  on public.artists;
create policy "opentune_artists_select_authenticated_guard"
  on public.artists
  as restrictive
  for select
  to authenticated
  using ((select auth.uid()) is not null);
drop policy if exists "opentune_artists_insert_authenticated"
  on public.artists;
create policy "opentune_artists_insert_authenticated"
  on public.artists
  for insert
  to authenticated
  with check ((select auth.uid()) is not null);
drop policy if exists "opentune_artists_insert_authenticated_guard"
  on public.artists;
create policy "opentune_artists_insert_authenticated_guard"
  on public.artists
  as restrictive
  for insert
  to authenticated
  with check ((select auth.uid()) is not null);
drop policy if exists "opentune_artists_update_admin" on public.artists;
create policy "opentune_artists_update_admin"
  on public.artists
  for update
  to authenticated
  using ((select public.is_current_user_admin()))
  with check ((select public.is_current_user_admin()));
drop policy if exists "opentune_artists_update_admin_guard" on public.artists;
create policy "opentune_artists_update_admin_guard"
  on public.artists
  as restrictive
  for update
  to authenticated
  using ((select public.is_current_user_admin()))
  with check ((select public.is_current_user_admin()));
drop policy if exists "opentune_artists_delete_admin" on public.artists;
create policy "opentune_artists_delete_admin"
  on public.artists
  for delete
  to authenticated
  using ((select public.is_current_user_admin()));
drop policy if exists "opentune_artists_delete_admin_guard" on public.artists;
create policy "opentune_artists_delete_admin_guard"
  on public.artists
  as restrictive
  for delete
  to authenticated
  using ((select public.is_current_user_admin()));

drop policy if exists "opentune_genres_select_authenticated" on public.genres;
create policy "opentune_genres_select_authenticated"
  on public.genres
  for select
  to authenticated
  using ((select auth.uid()) is not null);
drop policy if exists "opentune_genres_select_authenticated_guard"
  on public.genres;
create policy "opentune_genres_select_authenticated_guard"
  on public.genres
  as restrictive
  for select
  to authenticated
  using ((select auth.uid()) is not null);
drop policy if exists "opentune_genres_admin_update" on public.genres;
create policy "opentune_genres_admin_update"
  on public.genres
  for update
  to authenticated
  using ((select public.is_current_user_admin()))
  with check ((select public.is_current_user_admin()));
drop policy if exists "opentune_genres_admin_update_guard" on public.genres;
create policy "opentune_genres_admin_update_guard"
  on public.genres
  as restrictive
  for update
  to authenticated
  using ((select public.is_current_user_admin()))
  with check ((select public.is_current_user_admin()));
drop policy if exists "opentune_genres_admin_delete" on public.genres;
create policy "opentune_genres_admin_delete"
  on public.genres
  for delete
  to authenticated
  using ((select public.is_current_user_admin()));
drop policy if exists "opentune_genres_admin_delete_guard" on public.genres;
create policy "opentune_genres_admin_delete_guard"
  on public.genres
  as restrictive
  for delete
  to authenticated
  using ((select public.is_current_user_admin()));

drop policy if exists "opentune_genres_admin_insert" on public.genres;
drop policy if exists "opentune_genres_admin_insert_guard" on public.genres;
