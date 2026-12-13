# Supabase admin setup

1. Run `setup_genres_admin.sql` in the Supabase SQL Editor. It grants the
   permissions used by the admin screen, including admin catalog edits and
   deletes, while keeping song/album inserts scoped to their owners.
2. Deploy the user-management Edge Function from the repository root:

   ```powershell
   supabase login
   supabase link --project-ref jxglsxjwrhiugtxmvaxa
   supabase functions deploy admin-manage-user
   ```

The function uses Supabase's server-side `SUPABASE_SERVICE_ROLE_KEY` secret.
Never add that key to the Flutter app or commit it to the repository.
