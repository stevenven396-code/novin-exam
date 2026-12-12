import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405, headers: { ...cors, 'Content-Type': 'application/json' },
    });
  }

  try {
    const { teacher_id, pin } = await req.json();
    const teacherCode = String(teacher_id || '').trim().toUpperCase();
    const password = String(pin || '');
    if (!/^[A-Z0-9_-]{4,24}$/.test(teacherCode) || !password) {
      return new Response(JSON.stringify({ error: 'Enter a valid teacher ID and PIN.' }), {
        status: 400, headers: { ...cors, 'Content-Type': 'application/json' },
      });
    }

    const url = Deno.env.get('SUPABASE_URL');
    const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
    const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    if (!url || !anonKey || !serviceKey) throw new Error('Authentication service is not configured.');

    const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: profile, error: profileError } = await admin
      .from('profiles').select('id').eq('role', 'teacher')
      .eq('teacher_code', teacherCode).maybeSingle();

    if (profileError || !profile) {
      return new Response(JSON.stringify({ error: 'Invalid teacher ID or PIN.' }), {
        status: 401, headers: { ...cors, 'Content-Type': 'application/json' },
      });
    }

    const { data: userResult, error: userError } = await admin.auth.admin.getUserById(profile.id);
    const email = userResult?.user?.email;
    if (userError || !email) {
      return new Response(JSON.stringify({ error: 'Invalid teacher ID or PIN.' }), {
        status: 401, headers: { ...cors, 'Content-Type': 'application/json' },
      });
    }

    const auth = createClient(url, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
    });
    const { data: authData, error: authError } = await auth.auth.signInWithPassword({ email, password });
    if (authError || !authData.session) {
      return new Response(JSON.stringify({ error: 'Invalid teacher ID or PIN.' }), {
        status: 401, headers: { ...cors, 'Content-Type': 'application/json' },
      });
    }

    return new Response(JSON.stringify({
      access_token: authData.session.access_token,
      refresh_token: authData.session.refresh_token,
    }), {
      status: 200, headers: { ...cors, 'Content-Type': 'application/json' },
    });
  } catch {
    return new Response(JSON.stringify({ error: 'Unable to sign in right now. Please try again.' }), {
      status: 400, headers: { ...cors, 'Content-Type': 'application/json' },
    });
  }
});
