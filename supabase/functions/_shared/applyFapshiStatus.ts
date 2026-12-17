import type { SupabaseClient } from 'npm:@supabase/supabase-js@2'
import { type FapshiTransaction, mapPaymentStatus } from './fapshi.ts'

/** Apply a verified Fapshi transaction to wallets / payments / payouts. */
export async function applyVerifiedTransaction(
  admin: SupabaseClient,
  tx: FapshiTransaction,
) {
  const transType = (tx.transType || 'Collection').toLowerCase()
  const status = (tx.status || '').toUpperCase()

  if (transType === 'payout') {
    if (status === 'SUCCESSFUL') {
      const { data, error } = await admin.rpc('complete_withdrawal_success', {
        p_fapshi_trans_id: tx.transId,
        p_amount_xaf: tx.amount ?? null,
        p_raw_payload: tx,
      })
      if (error) throw error
      return { kind: 'payout' as const, result: data }
    }
    if (status === 'FAILED') {
      const { data, error } = await admin.rpc('fail_withdrawal', {
        p_fapshi_trans_id: tx.transId,
        p_error: tx.reason || 'payout_failed',
        p_raw_payload: tx,
      })
      if (error) throw error
      return { kind: 'payout' as const, result: data }
    }
    return { kind: 'payout' as const, result: { ok: true, ignored: true, status } }
  }

  // Collection
  if (status === 'SUCCESSFUL') {
    if (typeof tx.amount !== 'number') {
      throw new Error('missing_amount')
    }
    const { data, error } = await admin.rpc('confirm_payment_success', {
      p_fapshi_trans_id: tx.transId,
      p_amount_xaf: tx.amount,
      p_external_id: tx.externalId ?? null,
      p_medium: tx.medium ?? null,
      p_financial_trans_id: tx.financialTransId ?? null,
      p_revenue_xaf: tx.revenue ?? null,
      p_raw_payload: tx,
    })
    if (error) throw error
    return { kind: 'collection' as const, result: data }
  }

  if (status === 'FAILED' || status === 'EXPIRED' || status === 'PENDING' || status === 'CREATED') {
    const mapped = mapPaymentStatus(status)
    const { data, error } = await admin.rpc('mark_payment_status', {
      p_fapshi_trans_id: tx.transId,
      p_status: mapped,
      p_raw_payload: tx,
    })
    if (error) throw error
    return { kind: 'collection' as const, result: data }
  }

  return { kind: 'collection' as const, result: { ok: true, ignored: true, status } }
}
