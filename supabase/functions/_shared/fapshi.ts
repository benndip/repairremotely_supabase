/**
 * Thin Fapshi HTTP client. Keep payment-provider details here so wallet/accounting
 * logic can stay gateway-agnostic.
 *
 * Auth: apiuser + apikey headers (official docs).
 * Sandbox: https://sandbox.fapshi.com
 * Live:    https://live.fapshi.com
 */

export type FapshiEnvironment = 'sandbox' | 'live'

export type FapshiTransactionStatus =
  | 'CREATED'
  | 'PENDING'
  | 'SUCCESSFUL'
  | 'FAILED'
  | 'EXPIRED'

export interface FapshiTransaction {
  transId: string
  status: FapshiTransactionStatus
  medium?: 'mobile money' | 'orange money' | 'fapshi' | string
  serviceName?: string
  transType?: 'Collection' | 'Payout' | string
  amount?: number
  revenue?: number
  payerName?: string
  email?: string
  redirectUrl?: string
  externalId?: string
  userId?: string
  webhook?: string
  reason?: string
  financialTransId?: string
  dateInitiated?: string
  dateConfirmed?: string
  message?: string
}

export interface InitiatePayInput {
  amount: number
  email?: string
  redirectUrl?: string
  userId?: string
  externalId?: string
  message?: string
}

export interface InitiatePayResult {
  message?: string
  link: string
  transId: string
  dateInitiated?: string
}

export interface PayoutInput {
  amount: number
  phone: string
  medium?: 'mobile money' | 'orange money'
  name?: string
  email?: string
  userId?: string
  externalId?: string
  message?: string
}

export interface BalanceResult {
  service: string
  balance: number
  currency: string
}

export class FapshiError extends Error {
  statusCode: number
  body: unknown

  constructor(message: string, statusCode: number, body?: unknown) {
    super(message)
    this.name = 'FapshiError'
    this.statusCode = statusCode
    this.body = body
  }
}

function baseUrl(env: FapshiEnvironment): string {
  return env === 'live' ? 'https://live.fapshi.com' : 'https://sandbox.fapshi.com'
}

export interface FapshiClientOptions {
  apiUser: string
  apiKey: string
  environment?: FapshiEnvironment
}

export function createFapshiClient(opts: FapshiClientOptions) {
  const environment: FapshiEnvironment =
    opts.environment ||
    (opts.apiKey.startsWith('FAK_TEST_') ? 'sandbox' : opts.apiKey.startsWith('FAK_') ? 'live' : 'sandbox')

  const root = baseUrl(environment)

  async function request<T>(method: string, path: string, body?: unknown): Promise<T> {
    const res = await fetch(`${root}${path}`, {
      method,
      headers: {
        apiuser: opts.apiUser,
        apikey: opts.apiKey,
        'Content-Type': 'application/json',
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    })

    let data: unknown = null
    const text = await res.text()
    try {
      data = text ? JSON.parse(text) : null
    } catch {
      data = { message: text }
    }

    if (!res.ok) {
      const msg =
        data && typeof data === 'object' && data !== null && 'message' in data
          ? String((data as { message: unknown }).message)
          : `Fapshi request failed (${res.status})`
      throw new FapshiError(msg, res.status, data)
    }

    return data as T
  }

  return {
    environment,
    initiatePay(input: InitiatePayInput) {
      return request<InitiatePayResult>('POST', '/initiate-pay', input)
    },
    getPaymentStatus(transId: string) {
      return request<FapshiTransaction>('GET', `/payment-status/${encodeURIComponent(transId)}`)
    },
    getTransactionsByUserId(userId: string) {
      return request<FapshiTransaction[]>('GET', `/transaction/${encodeURIComponent(userId)}`)
    },
    payout(input: PayoutInput) {
      return request<{ message?: string; transId: string; dateInitiated?: string }>('POST', '/payout', input)
    },
    getBalance() {
      return request<BalanceResult>('GET', '/balance')
    },
  }
}

export function collectionClientFromEnv() {
  const apiUser = Deno.env.get('FAPSHI_COLLECTION_API_USER') || Deno.env.get('FAPSHI_API_USER')
  const apiKey = Deno.env.get('FAPSHI_COLLECTION_API_KEY') || Deno.env.get('FAPSHI_API_KEY')
  const environment = (Deno.env.get('FAPSHI_ENVIRONMENT') || 'sandbox') as FapshiEnvironment
  if (!apiUser || !apiKey) {
    throw new Error('Fapshi collection credentials are not configured')
  }
  return createFapshiClient({ apiUser, apiKey, environment })
}

export function payoutClientFromEnv() {
  const apiUser = Deno.env.get('FAPSHI_PAYOUT_API_USER')
  const apiKey = Deno.env.get('FAPSHI_PAYOUT_API_KEY')
  const environment = (Deno.env.get('FAPSHI_ENVIRONMENT') || 'sandbox') as FapshiEnvironment
  if (!apiUser || !apiKey) {
    throw new Error('Fapshi payout credentials are not configured')
  }
  return createFapshiClient({ apiUser, apiKey, environment })
}

export function mapPaymentStatus(status: string): 'created' | 'pending' | 'successful' | 'failed' | 'expired' {
  switch (status.toUpperCase()) {
    case 'CREATED':
      return 'created'
    case 'PENDING':
      return 'pending'
    case 'SUCCESSFUL':
      return 'successful'
    case 'FAILED':
      return 'failed'
    case 'EXPIRED':
      return 'expired'
    default:
      return 'pending'
  }
}
