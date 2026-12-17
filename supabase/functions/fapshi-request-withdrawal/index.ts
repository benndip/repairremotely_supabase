/**
 * Vendor withdrawal via Fapshi payout service.
 *
 * POST { amountXaf: number, medium: 'mobile money' | 'orange money', phone: string }
 * Auth: Bearer vendor JWT
 *
 * Reserves wallet funds first, checks payout balance, then calls POST /payout.
 * Never marks successful until webhook/verify confirms.
 *
 * Secrets: FAPSHI_PAYOUT_API_USER, FAPSHI_PAYOUT_API_KEY, FAPSHI_ENVIRONMENT
 */
import { corsHeaders, jsonResponse } from '../_shared/cors.ts'
import { FapshiError, payoutClientFromEnv } from '../_shared/fapshi.ts'
import { requireUser, serviceClient } from '../_shared/supabase.ts'

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return jsonResponse(405, { error: 'method_not_allowed' })

  try {
    const { client, user, error: authErr } = await requireUser(req)
    if (authErr || !user) return jsonResponse(401, { error: 'unauthenticated' })

    const body = await req.json().catch(() => ({}))
    const amountXaf = Number(body.amountXaf)
    const medium = body.medium === 'orange money' ? 'orange money' : body.medium === 'mobile money'
      ? 'mobile money'
      : null
    const phone = typeof body.phone === 'string' ? body.phone : ''

    if (!Number.isInteger(amountXaf) || amountXaf < 100) {
      return jsonResponse(400, { error: 'invalid_amount' })
    }
    if (!medium) return jsonResponse(400, { error: 'invalid_medium' })
    if (!phone) return jsonResponse(400, { error: 'invalid_phone' })

    // Optional: retry an awaiting_funds withdrawal instead of creating a new one
    const retryId = typeof body.withdrawalId === 'string' ? body.withdrawalId : null
    let withdrawal

    if (retryId) {
      const { data: rows, error } = await client
        .from('withdrawals')
        .select('*')
        .eq('id', retryId)
        .eq('vendor_id', user.id)
        .limit(1)
      if (error || !rows?.[0]) return jsonResponse(404, { error: 'withdrawal_not_found' })
      withdrawal = rows[0]
      if (!['awaiting_funds', 'pending'].includes(withdrawal.status)) {
        return jsonResponse(400, { error: 'withdrawal_not_retryable' })
      }
      if (withdrawal.fapshi_trans_id) {
        // Never initiate a second payout — verify existing first
        const fapshi = payoutClientFromEnv()
        const tx = await fapshi.getPaymentStatus(withdrawal.fapshi_trans_id)
        return jsonResponse(200, {
          withdrawalId: withdrawal.id,
          status: withdrawal.status,
          existingTransId: withdrawal.fapshi_trans_id,
          providerStatus: tx.status,
          message: 'Existing payout found — verify instead of creating a new one',
        })
      }
    } else {
      const { data, error } = await client.rpc('reserve_withdrawal', {
        p_amount_xaf: amountXaf,
        p_medium: medium,
        p_phone: phone,
      })
      if (error) {
        console.error('[fapshi-request-withdrawal] reserve', error.message)
        return jsonResponse(400, { error: error.message })
      }
      withdrawal = data
    }

    const fapshi = payoutClientFromEnv()
    let balance
    try {
      balance = await fapshi.getBalance()
    } catch (e) {
      console.error('[fapshi-request-withdrawal] balance', e)
      const admin = serviceClient()
      await admin.rpc('mark_withdrawal_awaiting_funds', { p_withdrawal_id: withdrawal.id })
      return jsonResponse(503, {
        error: 'payout_balance_unavailable',
        withdrawalId: withdrawal.id,
        status: 'awaiting_funds',
      })
    }

    if (typeof balance.balance === 'number' && balance.balance < withdrawal.amount_xaf) {
      const admin = serviceClient()
      await admin.rpc('mark_withdrawal_awaiting_funds', { p_withdrawal_id: withdrawal.id })
      return jsonResponse(409, {
        error: 'insufficient_payout_service_balance',
        withdrawalId: withdrawal.id,
        status: 'awaiting_funds',
        payoutServiceBalance: balance.balance,
        currency: balance.currency || 'XAF',
        message:
          'Fund the Fapshi payout service from the dashboard (transfer from collections), then retry this withdrawal.',
      })
    }

    let payout
    try {
      payout = await fapshi.payout({
        amount: withdrawal.amount_xaf,
        phone: withdrawal.phone,
        medium,
        userId: user.id.replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 100),
        externalId: withdrawal.external_id,
        message: `Repair Remotely withdrawal ${withdrawal.external_id}`,
      })
    } catch (e) {
      if (e instanceof FapshiError) {
        // Uncertain outcome — look up before failing reservation
        try {
          const list = await fapshi.getTransactionsByUserId(
            user.id.replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 100),
          )
          const match = (list || []).find((t) => t.externalId === withdrawal.external_id)
          if (match?.transId) {
            payout = { transId: match.transId }
          } else {
            const admin = serviceClient()
            await admin.rpc('fail_withdrawal', {
              p_withdrawal_id: withdrawal.id,
              p_error: e.message,
            })
            return jsonResponse(502, { error: 'payout_failed', withdrawalId: withdrawal.id })
          }
        } catch {
          const admin = serviceClient()
          await admin.rpc('mark_withdrawal_awaiting_funds', { p_withdrawal_id: withdrawal.id })
          return jsonResponse(503, {
            error: 'payout_uncertain',
            withdrawalId: withdrawal.id,
            status: 'awaiting_funds',
          })
        }
      } else {
        throw e
      }
    }

    const admin = serviceClient()
    const { data: attached, error: attachErr } = await admin.rpc('attach_fapshi_payout', {
      p_withdrawal_id: withdrawal.id,
      p_fapshi_trans_id: payout.transId,
    })
    if (attachErr) {
      console.error('[fapshi-request-withdrawal] attach', attachErr.message)
      return jsonResponse(500, {
        error: 'payout_attach_failed',
        withdrawalId: withdrawal.id,
        transId: payout.transId,
      })
    }

    return jsonResponse(200, {
      withdrawalId: attached.id,
      status: attached.status,
      transId: attached.fapshi_trans_id,
      amount: attached.amount_xaf,
      currency: 'XAF',
      payoutServiceBalance: balance.balance,
    })
  } catch (e) {
    const message = e instanceof Error ? e.message : 'internal_error'
    console.error('[fapshi-request-withdrawal]', message)
    return jsonResponse(500, { error: 'internal_error' })
  }
})
