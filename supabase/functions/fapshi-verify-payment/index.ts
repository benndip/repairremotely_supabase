/**
 * Verify a payment with Fapshi (never trust redirect alone).
 *
 * POST { paymentId?: uuid, transId?: string }
 * Auth: Bearer user JWT (buyer or staff)
 */
import { corsHeaders, jsonResponse } from '../_shared/cors.ts'
import { applyVerifiedTransaction } from '../_shared/applyFapshiStatus.ts'
import { collectionClientFromEnv, FapshiError } from '../_shared/fapshi.ts'
import { requireUser, serviceClient } from '../_shared/supabase.ts'

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return jsonResponse(405, { error: 'method_not_allowed' })

  try {
    const { client, user, error: authErr } = await requireUser(req)
    if (authErr || !user) return jsonResponse(401, { error: 'unauthenticated' })

    const body = await req.json().catch(() => ({}))
    const paymentId = typeof body.paymentId === 'string' ? body.paymentId : null
    const transId = typeof body.transId === 'string' ? body.transId : null

    if (!paymentId && !transId) {
      return jsonResponse(400, { error: 'payment_id_or_trans_id_required' })
    }

    let query = client.from('payments').select('*').limit(1)
    if (paymentId) query = query.eq('id', paymentId)
    else query = query.eq('fapshi_trans_id', transId!)

    const { data: rows, error } = await query
    if (error) return jsonResponse(400, { error: error.message })
    const payment = rows?.[0]
    if (!payment) return jsonResponse(404, { error: 'payment_not_found' })

    if (payment.buyer_id !== user.id) {
      const { data: staff } = await client.rpc('is_staff')
      if (!staff) return jsonResponse(403, { error: 'forbidden' })
    }

    if (!payment.fapshi_trans_id) {
      return jsonResponse(400, { error: 'payment_not_initiated' })
    }

    const fapshi = collectionClientFromEnv()
    const tx = await fapshi.getPaymentStatus(payment.fapshi_trans_id)

    if (typeof tx.amount === 'number' && tx.amount !== payment.amount_xaf) {
      console.error('[fapshi-verify-payment] amount mismatch', {
        expected: payment.amount_xaf,
        got: tx.amount,
      })
      return jsonResponse(409, { error: 'amount_mismatch' })
    }
    if (tx.externalId && tx.externalId !== payment.external_id) {
      return jsonResponse(409, { error: 'external_id_mismatch' })
    }

    const admin = serviceClient()
    const applied = await applyVerifiedTransaction(admin, tx)

    return jsonResponse(200, {
      paymentId: payment.id,
      transId: tx.transId,
      status: tx.status,
      applied,
    })
  } catch (e) {
    const message = e instanceof Error ? e.message : 'internal_error'
    console.error('[fapshi-verify-payment]', message)
    if (e instanceof FapshiError) {
      return jsonResponse(502, { error: 'payment_provider_error' })
    }
    return jsonResponse(500, { error: 'internal_error' })
  }
})
