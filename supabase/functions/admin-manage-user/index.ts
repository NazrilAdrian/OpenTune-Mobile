import { createClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function respond(status: number, body: Record<string, string>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (request.method !== 'POST') {
    return respond(405, { error: 'Method not allowed.' });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return respond(500, { error: 'Supabase function secrets are missing.' });
  }

  const authorization = request.headers.get('Authorization');
  const accessToken = authorization?.match(/^Bearer (.+)$/i)?.[1];
  if (!accessToken) return respond(401, { error: 'Authentication required.' });

  const authClient = createClient(supabaseUrl, anonKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: authData, error: authError } =
    await authClient.auth.getUser(accessToken);
  if (authError || !authData.user) {
    return respond(401, { error: 'Invalid authentication token.' });
  }

  let payload: Record<string, unknown>;
  try {
    const body: unknown = await request.json();
    if (typeof body !== 'object' || body === null || Array.isArray(body)) {
      return respond(400, { error: 'Request body must be an object.' });
    }
    payload = body as Record<string, unknown>;
  } catch {
    return respond(400, { error: 'Invalid JSON body.' });
  }

  const targetUserId =
    typeof payload.userId === 'string' ? payload.userId.trim() : '';
  if (!targetUserId) return respond(400, { error: 'userId is required.' });
  if (targetUserId === authData.user.id) {
    return respond(400, { error: 'You cannot modify your own admin account.' });
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: callerProfile, error: callerError } = await adminClient
    .from('users')
    .select('role')
    .eq('user_id', authData.user.id)
    .maybeSingle();
  if (callerError) return respond(500, { error: 'Could not verify admin role.' });
  if (`${callerProfile?.role ?? ''}`.toLowerCase() !== 'admin') {
    return respond(403, { error: 'Admin role required.' });
  }

  const { data: targetProfile, error: targetError } = await adminClient
    .from('users')
    .select('user_id, role')
    .eq('user_id', targetUserId)
    .maybeSingle();
  if (targetError) return respond(500, { error: 'Could not load target user.' });
  if (!targetProfile) return respond(404, { error: 'User not found.' });

  if (payload.action === 'set_role') {
    const role =
      typeof payload.role === 'string' ? payload.role.trim().toLowerCase() : '';
    if (role !== 'admin' && role !== 'user') {
      return respond(400, { error: 'Role must be admin or user.' });
    }

    if (
      `${targetProfile.role}`.toLowerCase() === 'admin' &&
      role !== 'admin'
    ) {
      const { count, error } = await adminClient
        .from('users')
        .select('user_id', { count: 'exact', head: true })
        .eq('role', 'admin');
      if (error) return respond(500, { error: 'Could not verify admin count.' });
      if ((count ?? 0) <= 1) {
        return respond(409, { error: 'Cannot demote the last admin.' });
      }
    }

    const { data: updated, error } = await adminClient
      .from('users')
      .update({ role })
      .eq('user_id', targetUserId)
      .select('user_id')
      .maybeSingle();
    if (error) return respond(400, { error: error.message });
    if (!updated) return respond(404, { error: 'User not found.' });
    return respond(200, { message: 'User role updated.' });
  }

  if (payload.action === 'delete') {
    if (`${targetProfile.role}`.toLowerCase() === 'admin') {
      const { count, error } = await adminClient
        .from('users')
        .select('user_id', { count: 'exact', head: true })
        .eq('role', 'admin');
      if (error) return respond(500, { error: 'Could not verify admin count.' });
      if ((count ?? 0) <= 1) {
        return respond(409, { error: 'Cannot delete the last admin.' });
      }
    }

    const { error: deleteAuthError } =
      await adminClient.auth.admin.deleteUser(targetUserId);
    if (deleteAuthError) return respond(400, { error: deleteAuthError.message });

    const { error: deleteProfileError } = await adminClient
      .from('users')
      .delete()
      .eq('user_id', targetUserId);
    if (deleteProfileError) {
      return respond(500, {
        error: 'Auth account was deleted, but its profile cleanup failed.',
      });
    }
    return respond(200, { message: 'User deleted.' });
  }

  return respond(400, { error: 'Unsupported action.' });
});
