import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  try {
    const url = Deno.env.get('SUPABASE_URL')!;
    const anon = Deno.env.get('SUPABASE_ANON_KEY')!;
    const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const authHeader = req.headers.get('Authorization') || '';
    const caller = createClient(url, anon, { global: { headers: { Authorization: authHeader } } });
    const { data: { user } } = await caller.auth.getUser();
    if (!user) return new Response(JSON.stringify({ error: 'Unauthorized' }), { status: 401, headers: cors });
    const admin = createClient(url, service);
    const { data: teacher } = await admin.from('profiles').select('role').eq('id', user.id).single();
    if (teacher?.role !== 'teacher') return new Response(JSON.stringify({ error: 'Teacher access required' }), { status: 403, headers: cors });
    const { code, pin, display_name, level } = await req.json();
    if (!code || !pin || !display_name || !['A1','A2','B1','B2'].includes(level)) throw new Error('Missing or invalid student details');
    if (!/^[A-Za-z0-9_-]{4,24}$/.test(code) || String(pin).length < 6) throw new Error('Student code must be 4–24 characters and PIN at least 6 characters');
    const email = `${String(code).toLowerCase()}@students.novin.invalid`;
    const { data: created, error: createError } = await admin.auth.admin.createUser({ email, password: String(pin), email_confirm: true, user_metadata: { display_name, role: 'student' } });
    if (createError) throw createError;
    const { error: profileError } = await admin.from('profiles').insert({ id: created.user.id, role: 'student', display_name, student_code: code, level });
    if (profileError) { await admin.auth.admin.deleteUser(created.user.id); throw profileError; }
    return new Response(JSON.stringify({ id: created.user.id, student_code: code, display_name, level }), { headers: { ...cors, 'Content-Type': 'application/json' } });
  } catch (e) {
    return new Response(JSON.stringify({ error: e instanceof Error ? e.message : 'Unknown error' }), { status: 400, headers: { ...cors, 'Content-Type': 'application/json' } });
  }
});
