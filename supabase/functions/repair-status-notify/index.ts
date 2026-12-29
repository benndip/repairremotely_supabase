/**
 * Email the customer when staff marks a repair completed or beyond repair.
 *
 * POST { repairId: uuid }
 * Caller must be a signed-in staff account. The function reads the saved row
 * and sends the mail to the booking email, or the account email if needed.
 *
 * Secrets:
 *   REPAIR_NOTIFY_EMAIL   default computerrepairsagency@gmail.com
 *   REPAIR_MAIL_FROM
 *   RESEND_API_KEY
 *   SMTP_HOST SMTP_PORT SMTP_USER SMTP_PASS SMTP_FROM
 *
 * Deploy:
 *   npx supabase functions deploy repair-status-notify --yes
 */
import nodemailer from 'npm:nodemailer@6.9.16'
import { corsHeaders, jsonResponse } from '../_shared/cors.ts'
import { requireUser, serviceClient } from '../_shared/supabase.ts'

const DEFAULT_FROM = 'computerrepairsagency@gmail.com'
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/
const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
const OUTCOMES = new Set(['completed', 'beyond_repair'])

type RepairRow = {
  id: string
  user_id: string | null
  full_name: string | null
  email: string | null
  device: string | null
  description: string | null
  status: string
  customer_outcome_notified_at: string | null
}

function isLocalStack() {
  const url = Deno.env.get('SUPABASE_URL') || ''
  return /127\.0\.0\.1|localhost|kong:8000/.test(url)
}

function bookingRef(id: string) {
  return 'RR-' + id.replace(/-/g, '').slice(0, 6).toUpperCase()
}

function outcomeCopy(status: string, name: string, ref: string, device: string, reason: string) {
  const who = name || 'there'
  const machine = device || 'your device'
  if (status === 'beyond_repair') {
    return {
      subject: `Your repair ${ref} is beyond repair`,
      text: [
        `Hello ${who},`,
        '',
        `We looked at ${machine} (booking ${ref}) and it is beyond repair.`,
        reason ? `Note from the workshop: ${reason}` : '',
        '',
        'Reply to this email if you have questions.',
        '',
        'Repair Remotely',
      ]
        .filter((line, index, lines) => line !== '' || lines[index - 1] !== '')
        .join('\n'),
    }
  }
  return {
    subject: `Your repair ${ref} is completed`,
    text: [
      `Hello ${who},`,
      '',
      `Your repair for ${machine} (booking ${ref}) is completed.`,
      reason ? `Note from the workshop: ${reason}` : '',
      '',
      'Reply to this email if you have questions.',
      '',
      'Repair Remotely',
    ]
      .filter((line, index, lines) => line !== '' || lines[index - 1] !== '')
      .join('\n'),
  }
}

async function sendWithResend(to: string, subject: string, text: string) {
  const key = Deno.env.get('RESEND_API_KEY')
  const from = Deno.env.get('REPAIR_MAIL_FROM')
  if (!key || !from) return false

  const res = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${key}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      from,
      to: [to],
      reply_to: Deno.env.get('REPAIR_NOTIFY_EMAIL') || DEFAULT_FROM,
      subject,
      text,
    }),
  })
  if (!res.ok) {
    const detail = await res.text()
    throw new Error(`resend_failed:${res.status}:${detail.slice(0, 180)}`)
  }
  return true
}

async function sendWithSmtp(to: string, subject: string, text: string) {
  const local = isLocalStack()
  const host = Deno.env.get('SMTP_HOST') || (local ? 'inbucket' : '')
  if (!host) return false

  const port = Number(Deno.env.get('SMTP_PORT') || (local ? '1025' : '587'))
  const user = Deno.env.get('SMTP_USER') || ''
  const pass = Deno.env.get('SMTP_PASS') || ''
  const fromAddress =
    Deno.env.get('SMTP_FROM') || Deno.env.get('REPAIR_MAIL_FROM') || user || DEFAULT_FROM
  const replyTo = Deno.env.get('REPAIR_NOTIFY_EMAIL') || DEFAULT_FROM

  const transporter = nodemailer.createTransport({
    host,
    port,
    secure: port === 465,
    requireTLS: port === 587,
    auth: user && pass ? { user, pass: pass.replace(/\s+/g, '') } : undefined,
  })

  await transporter.sendMail({
    from: `"Repair Remotely" <${fromAddress}>`,
    to,
    replyTo,
    subject,
    text,
  })
  return true
}

function firstEmail(...values: Array<string | null | undefined>) {
  for (const value of values) {
    const email = (value || '').trim()
    if (EMAIL_RE.test(email)) return email
  }
  return ''
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return jsonResponse(405, { error: 'method_not_allowed' })

  try {
    const { user, error: authError } = await requireUser(req)
    if (authError || !user) return jsonResponse(401, { error: 'unauthenticated' })

    const payload = await req.json().catch(() => ({}))
    const repairId = typeof payload.repairId === 'string' ? payload.repairId.trim() : ''
    if (!UUID_RE.test(repairId)) return jsonResponse(400, { error: 'repair_id_required' })

    const admin = serviceClient()
    const { data: staff, error: staffErr } = await admin
      .from('users')
      .select('role, suspended_at')
      .eq('id', user.id)
      .maybeSingle()
    if (staffErr) {
      console.error('[repair-status-notify] staff', staffErr.message)
      return jsonResponse(500, { error: 'notify_failed' })
    }
    const role = staff?.role
    if (!staff || staff.suspended_at || (role !== 'admin' && role !== 'super-admin')) {
      return jsonResponse(403, { error: 'not_allowed' })
    }

    const { data, error } = await admin
      .from('repairs')
      .select(
        'id, user_id, full_name, email, device, description, status, customer_outcome_notified_at',
      )
      .eq('id', repairId)
      .maybeSingle()

    if (error) {
      console.error('[repair-status-notify] load', error.message)
      return jsonResponse(500, { error: 'notify_failed' })
    }
    const row = data as RepairRow | null
    if (!row) return jsonResponse(404, { error: 'repair_not_found' })
    if (!OUTCOMES.has(row.status)) return jsonResponse(400, { error: 'repair_not_closed' })
    if (row.customer_outcome_notified_at) return jsonResponse(200, { ok: true, alreadySent: true })

    let accountEmail = ''
    let accountName = ''
    if (row.user_id) {
      const { data: account, error: accountErr } = await admin
        .from('users')
        .select('email, first_name, last_name')
        .eq('id', row.user_id)
        .maybeSingle()
      if (accountErr) {
        console.error('[repair-status-notify] account', accountErr.message)
        return jsonResponse(500, { error: 'notify_failed' })
      }
      accountEmail = account?.email || ''
      accountName = [account?.first_name, account?.last_name].filter(Boolean).join(' ').trim()
    }

    const to = firstEmail(row.email, accountEmail)
    if (!to) return jsonResponse(400, { error: 'email_required' })

    const { data: audit } = await admin
      .from('admin_audit_events')
      .select('detail')
      .eq('action', 'repair_status_changed')
      .eq('target_table', 'repairs')
      .eq('target_id', repairId)
      .order('created_at', { ascending: false })
      .limit(1)
      .maybeSingle()
    const detail = (audit?.detail ?? {}) as { status?: string; reason?: string }
    const reason =
      detail.status === row.status && typeof detail.reason === 'string' ? detail.reason.trim() : ''

    const name = row.full_name?.trim() || accountName || 'there'
    const copy = outcomeCopy(row.status, name, bookingRef(row.id), row.device?.trim() || '', reason)

    const sentResend = await sendWithResend(to, copy.subject, copy.text)
    const sentSmtp = sentResend ? true : await sendWithSmtp(to, copy.subject, copy.text)
    if (!sentSmtp) throw new Error('mail_not_configured')

    const { error: markErr } = await admin
      .from('repairs')
      .update({ customer_outcome_notified_at: new Date().toISOString() })
      .eq('id', repairId)
    if (markErr) console.error('[repair-status-notify] mark', markErr.message)

    return jsonResponse(200, { ok: true })
  } catch (e) {
    console.error('[repair-status-notify]', e instanceof Error ? e.message : e)
    return jsonResponse(500, { error: 'notify_failed' })
  }
})
