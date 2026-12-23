import { withSupabase } from 'npm:@supabase/server@^1'

export default {
  fetch: withSupabase({ auth: 'user' }, async (request, ctx) => {
    if (request.method !== 'POST') {
      return Response.json({ error: 'Method not allowed.' }, { status: 405 })
    }

    // Read the caller's role with their user-scoped client. The role is never
    // accepted from the request body, so a caller cannot promote themselves.
    const { data: profile, error: profileReadError } = await ctx.supabase
      .from('profiles')
      .select('role')
      .eq('id', ctx.userClaims.id)
      .maybeSingle()

    if (profileReadError) {
      return Response.json({ error: 'Could not verify your shop role.' }, { status: 500 })
    }
    if (profile?.role !== 'admin') {
      return Response.json({ error: 'Only the admin can create staff accounts.' }, { status: 403 })
    }

    let body: { email?: unknown; password?: unknown }
    try {
      body = await request.json()
    } catch {
      return Response.json({ error: 'Invalid request body.' }, { status: 400 })
    }

    const email = typeof body.email === 'string' ? body.email.trim().toLowerCase() : ''
    const password = typeof body.password === 'string' ? body.password : ''
    if (!email.includes('@') || password.length < 8) {
      return Response.json({ error: 'Enter a valid email and a password of at least 8 characters.' }, { status: 400 })
    }

    // Admin Auth operations require a server-only key. ctx.supabaseAdmin is
    // provided by @supabase/server and is never sent to the Flutter client.
    const { data: created, error: createError } = await ctx.supabaseAdmin.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
    })

    if (createError || !created.user) {
      return Response.json({ error: createError?.message ?? 'Could not create the account.' }, { status: 400 })
    }

    const { error: roleError } = await ctx.supabaseAdmin
      .from('profiles')
      .insert({ id: created.user.id, role: 'staff' })

    if (roleError) {
      await ctx.supabaseAdmin.auth.admin.deleteUser(created.user.id)
      return Response.json({ error: 'Account creation failed while assigning the staff role.' }, { status: 500 })
    }

    return Response.json({ id: created.user.id, email, role: 'staff' }, { status: 201 })
  }),
}
