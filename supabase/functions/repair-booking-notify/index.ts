/**
 * Email the agency when a customer books a repair.
 *
 * POST { repairId: uuid }
 * Guests may call this after they insert a booking. The function reads the
 * saved row and sends the mail. Reply-To is the email the customer entered.
 *
 * Secrets:
 *   REPAIR_NOTIFY_EMAIL   default computerrepairsagency@gmail.com
 *   REPAIR_MAIL_FROM
 *   RESEND_API_KEY
 *   SMTP_HOST SMTP_PORT SMTP_USER SMTP_PASS SMTP_FROM
 *
 * Deploy:
 *   npx supabase functions deploy repair-booking-notify --no-verify-jwt --yes
 */
import nodemailer from 'npm:nodemailer@6.9.16'
import { corsHeaders, jsonResponse } from '../_shared/cors.ts'
import { serviceClient } from '../_shared/supabase.ts'

const DEFAULT_TO = 'computerrepairsagency@gmail.com'
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/
const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i

type RepairRow = {
  id: string
  full_name: string | null
  phone_number: string | null
  email: string | null
  device: string | null
  problem_tags: string | null
  description: string | null
  city: string | null
  country: string | null
  image_one: string | null
  image_two: string | null
  voice_url: string | null
  created_at: string
  agency_notified_at: string | null
}

function notifyTo() {
  return (Deno.env.get('REPAIR_NOTIFY_EMAIL') || DEFAULT_TO).trim()
}

function isLocalStack() {
  const url = Deno.env.get('SUPABASE_URL') || ''
  return /127\.0\.0\.1|localhost|kong:8000/.test(url)
}

function bookingText(row: RepairRow) {
  const lines = [
    'A customer booked a repair on Repair Remotely.',
    '',
    `Name: ${row.full_name || '—'}`,
    `Email: ${row.email || '—'}`,
    `Phone: ${row.phone_number || '—'}`,
    `Device: ${row.device || '—'}`,
    `Place: ${[row.city, row.country].filter(Boolean).join(', ') || '—'}`,
    `Problems: ${row.problem_tags || '—'}`,
    `Photos: ${[row.image_one, row.image_two].filter(Boolean).length}`,
    `Voice note: ${row.voice_url ? 'Yes' : 'No'}`,
    `Booking: ${row.id}`,
    '',
    'Problem:',
    row.description?.trim() || '—',
    '',
    'Reply to this email to write back to the customer.',
  ]
  return lines.join('\n')
}

async function sendWithResend(row: RepairRow, to: string, text: string) {
  const key = Deno.env.get('RESEND_API_KEY')
  const from = Deno.env.get('REPAIR_MAIL_FROM')
  if (!key || !from) return false

  const customer = row.email || ''
  const name = row.full_name?.trim() || 'Customer'
  const res = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${key}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      from,
      to: [to],
      reply_to: customer,
      subject: `Repair booking from ${name}`,
      text,
    }),
  })
  if (!res.ok) {
    const detail = await res.text()
    throw new Error(`resend_failed:${res.status}:${detail.slice(0, 180)}`)
  }
  return true
}

async function sendWithSmtp(row: RepairRow, to: string, text: string) {
  const local = isLocalStack()
  const host = Deno.env.get('SMTP_HOST') || (local ? 'inbucket' : '')
  if (!host) return false

  const port = Number(Deno.env.get('SMTP_PORT') || (local ? '1025' : '587'))
  const user = Deno.env.get('SMTP_USER') || ''
  const pass = Deno.env.get('SMTP_PASS') || ''
  const fromAddress = Deno.env.get('SMTP_FROM') || Deno.env.get('REPAIR_MAIL_FROM') || user || to
  const customer = row.email || ''
  const name = row.full_name?.trim() || 'Customer'

  const transporter = nodemailer.createTransport({
    host,
    port,
    secure: port === 465,
    requireTLS: port === 587,
    auth: user && pass ? { user, pass: pass.replace(/\s+/g, '') } : undefined,
  })

  await transporter.sendMail({
    from: `"${name} (${customer})" <${fromAddress}>`,
    to,
    replyTo: customer,
    subject: `Repair booking from ${name}`,
    text,
  })
  return true
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return jsonResponse(405, { error: 'method_not_allowed' })

  try {
    const payload = await req.json().catch(() => ({}))
    const repairId = typeof payload.repairId === 'string' ? payload.repairId.trim() : ''
    if (!UUID_RE.test(repairId)) return jsonResponse(400, { error: 'repair_id_required' })

    const admin = serviceClient()
    const { data, error } = await admin
      .from('repairs')
      .select(
        'id, full_name, phone_number, email, device, problem_tags, description, city, country, image_one, image_two, voice_url, created_at, agency_notified_at',
      )
      .eq('id', repairId)
      .maybeSingle()

    if (error) {
      console.error('[repair-booking-notify] load', error.message)
      return jsonResponse(500, { error: 'notify_failed' })
    }
    const row = data as RepairRow | null
    if (!row) return jsonResponse(404, { error: 'repair_not_found' })
    if (row.agency_notified_at) return jsonResponse(200, { ok: true, alreadySent: true })

    const email = (row.email || '').trim()
    if (!EMAIL_RE.test(email)) return jsonResponse(400, { error: 'email_required' })

    const created = Date.parse(row.created_at)
    if (!Number.isFinite(created) || Date.now() - created > 2 * 60 * 60 * 1000) {
      return jsonResponse(400, { error: 'repair_too_old' })
    }

    const to = notifyTo()
    const text = bookingText({ ...row, email })

    const sentResend = await sendWithResend(row, to, text)
    const sentSmtp = sentResend ? true : await sendWithSmtp(row, to, text)
    if (!sentSmtp) throw new Error('mail_not_configured')

    const { error: markErr } = await admin
      .from('repairs')
      .update({ agency_notified_at: new Date().toISOString() })
      .eq('id', repairId)
    if (markErr) console.error('[repair-booking-notify] mark', markErr.message)

    return jsonResponse(200, { ok: true })
  } catch (e) {
    console.error('[repair-booking-notify]', e instanceof Error ? e.message : e)
    return jsonResponse(500, { error: 'notify_failed' })
  }
})
