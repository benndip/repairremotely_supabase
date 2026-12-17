/**
 * Initiate a Fapshi hosted checkout (Initiate Pay) for an awaiting_payment purchase.
 *
 * POST { purchaseId: uuid, redirectUrl?: string }
 * Auth: Bearer user JWT
 *
 * Secrets: FAPSHI_COLLECTION_API_USER, FAPSHI_COLLECTION_API_KEY, FAPSHI_ENVIRONMENT
 */
import { corsHeaders, jsonResponse } from '../_shared/cors.ts'
import { collectionClientFromEnv, FapshiError } from '../_shared/fapshi.ts'
import { requireUser, serviceClient } from '../_shared/supabase.ts'

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders })
  if (req.method !== 'POST') return jsonResponse(405, { error: 'method_not_allowed' })

  try {
    const { client, user, error: authErr } = await requireUser(req)
    if (authErr || !user) return jsonResponse(401, { error: 'unauthenticated' })

    const body = await req.json().catch(() => ({}))
    const purchaseId = typeof body.purchaseId === 'string' ? body.purchaseId : ''
    const redirectUrl =
      typeof body.redirectUrl === 'string' && body.redirectUrl.startsWith('http')
        ? body.redirectUrl
        : Deno.env.get('FAPSHI_PAYMENT_REDIRECT_URL') || undefined

    if (!purchaseId) return jsonResponse(400, { error: 'purchase_id_required' })

    const { data: payment, error: prepErr } = await client.rpc('prepare_fapshi_payment', {
      p_purchase_id: purchaseId,
    })
    if (prepErr) {
      console.error('[fapshi-initiate-payment] prepare', prepErr.message)
      return jsonResponse(400, { error: prepErr.message })
    }

    if (payment?.payment_link && payment?.fapshi_trans_id) {
      return jsonResponse(200, {
        paymentId: payment.id,
        externalId: payment.external_id,
        transId: payment.fapshi_trans_id,
        link: payment.payment_link,
        amount: payment.amount_xaf,
        currency: 'XAF',
        reused: true,
      })
    }

    const fapshi = collectionClientFromEnv()
    let initiated
    try {
      initiated = await fapshi.initiatePay({
        amount: payment.amount_xaf,
        email: user.email || undefined,
        redirectUrl,
        userId: user.id.replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 100),
        externalId: payment.external_id,
        message: `Repair Remotely order ${payment.external_id}`,
      })
    } catch (e) {
      if (e instanceof FapshiError && (e.statusCode === 408 || e.statusCode >= 500)) {
        // Timeout / uncertain — look up by userId before creating another charge
        try {
          const existing = await fapshi.getTransactionsByUserId(
            user.id.replace(/[^a-zA-Z0-9_-]/g, '').slice(0, 100),
          )
          const match = (existing || []).find((t) => t.externalId === payment.external_id)
          if (match?.transId) {
            initiated = {
              link: (match as { link?: string }).link || '',
              transId: match.transId,
              message: 'recovered',
            }
          } else {
            throw e
          }
        } catch {
          throw e
        }
      } else {
        throw e
      }
    }

    if (!initiated?.transId) {
      return jsonResponse(502, { error: 'fapshi_initiation_failed' })
    }

    const admin = serviceClient()
    const { data: attached, error: attachErr } = await admin.rpc('attach_fapshi_payment_initiation', {
      p_payment_id: payment.id,
      p_fapshi_trans_id: initiated.transId,
      p_payment_link: initiated.link || '',
    })
    if (attachErr) {
      console.error('[fapshi-initiate-payment] attach', attachErr.message)
      return jsonResponse(500, { error: 'payment_attach_failed' })
    }

    return jsonResponse(200, {
      paymentId: attached.id,
      externalId: attached.external_id,
      transId: attached.fapshi_trans_id,
      link: attached.payment_link,
      amount: attached.amount_xaf,
      currency: 'XAF',
      reused: false,
    })
  } catch (e) {
    const message = e instanceof Error ? e.message : 'internal_error'
    console.error('[fapshi-initiate-payment]', message)
    if (e instanceof FapshiError) {
      return jsonResponse(502, { error: 'payment_provider_error' })
    }
    return jsonResponse(500, { error: 'internal_error' })
  }
})
