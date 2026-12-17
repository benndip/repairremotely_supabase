/**
 * Fapshi webhook receiver.
 *
 * Auth: static header x-wh-secret (dashboard secret). Not an HMAC.
 * Always re-verifies with GET /payment-status (or payout status via same endpoint)
 * before mutating wallets.
 *
 * Secrets: FAPSHI_WEBHOOK_SECRET, FAPSHI_COLLECTION_*, FAPSHI_PAYOUT_*
 *
 * Configure verify_jwt = false for this function (Fapshi has no Supabase JWT).
 */
import { corsHeaders, jsonResponse } from '../_shared/cors.ts'
import { applyVerifiedTransaction } from '../_shared/applyFapshiStatus.ts'
import {
  collectionClientFromEnv,
  payoutClientFromEnv,
  type FapshiTransaction,
} from '../_shared/fapshi.ts'
import { serviceClient } from '../_shared/supabase.ts'

function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false
  let out = 0
  for (let i = 0; i < a.length; i++) out |= a.charCodeAt(i) ^ b.charCodeAt(i)
  return out === 0
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return jsonResponse(405, { error: 'method_not_allowed' })

  try {
    const expected = Deno.env.get('FAPSHI_WEBHOOK_SECRET') || ''
    const provided = req.headers.get('x-wh-secret') || ''
    if (!expected || !provided || !timingSafeEqual(expected, provided)) {
      return jsonResponse(401, { error: 'invalid_webhook_secret' })
    }

    const payload = (await req.json().catch(() => null)) as FapshiTransaction | null
    if (!payload?.transId || !payload?.status) {
      return jsonResponse(400, { error: 'invalid_payload' })
    }

    const admin = serviceClient()

    // Audit / idempotency record first
    const { data: event, error: evErr } = await admin.rpc('record_payment_webhook', {
      p_fapshi_trans_id: payload.transId,
      p_status: payload.status,
      p_trans_type: payload.transType || null,
      p_payload: payload,
    })
    if (evErr) {
      console.error('[fapshi-webhook] record', evErr.message)
      // Still continue — never lose a chance to reconcile
    } else if (event?.processing_status === 'processed') {
      return jsonResponse(200, { ok: true, duplicate: true })
    }

    const transType = (payload.transType || 'Collection').toLowerCase()
    const client = transType === 'payout' ? payoutClientFromEnv() : collectionClientFromEnv()

    // Server-to-server confirmation (required: webhook secret is static, not a signature)
    const verified = await client.getPaymentStatus(payload.transId)

    const applied = await applyVerifiedTransaction(admin, verified)

    if (event?.id) {
      await admin
        .from('payment_webhook_events')
        .update({
          processing_status: 'processed',
          processed_at: new Date().toISOString(),
          payment_id:
            applied.kind === 'collection' && applied.result && typeof applied.result === 'object'
              ? (applied.result as { payment_id?: string }).payment_id ?? null
              : null,
          withdrawal_id:
            applied.kind === 'payout' && applied.result && typeof applied.result === 'object'
              ? (applied.result as { withdrawal_id?: string }).withdrawal_id ?? null
              : null,
        })
        .eq('id', event.id)
    }

    return jsonResponse(200, { ok: true, applied })
  } catch (e) {
    const message = e instanceof Error ? e.message : 'internal_error'
    console.error('[fapshi-webhook]', message)
    // Return 200 for duplicate business errors that are safe; 500 otherwise so dashboard can resend
    return jsonResponse(500, { error: 'webhook_processing_failed' })
  }
})
