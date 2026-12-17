import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2'

export function userClientFromRequest(req: Request): SupabaseClient {
  const url = Deno.env.get('SUPABASE_URL')
  const anon = Deno.env.get('SUPABASE_ANON_KEY')
  if (!url || !anon) throw new Error('Supabase URL/anon key missing')

  const auth = req.headers.get('Authorization') || ''
  return createClient(url, anon, {
    global: { headers: { Authorization: auth } },
    auth: { persistSession: false, autoRefreshToken: false },
  })
}

export function serviceClient(): SupabaseClient {
  const url = Deno.env.get('SUPABASE_URL')
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  if (!url || !key) throw new Error('Supabase service role is not configured')
  return createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
}

export async function requireUser(req: Request) {
  const client = userClientFromRequest(req)
  const { data, error } = await client.auth.getUser()
  if (error || !data.user) {
    return { client, user: null as null, error: 'unauthenticated' as const }
  }
  return { client, user: data.user, error: null as null }
}
