/**
 * Production upload edge function.
 * Set secrets:
 *   SUPABASE_S3_ACCESS_KEY_ID
 *   SUPABASE_S3_SECRET_ACCESS_KEY
 *   SUPABASE_S3_ENDPOINT
 *   SUPABASE_S3_REGION
 *
 * Deploy from this project:
 *   supabase functions deploy storage-upload --project-ref baerfogfstmxwohgbzrb
 */
import { GetObjectCommand, PutObjectCommand, S3Client } from 'npm:@aws-sdk/client-s3@3'
import { getSignedUrl } from 'npm:@aws-sdk/s3-request-presigner@3'

const BUCKETS = new Set([
  'avatars',
  'kyc',
  'laptops',
  'rental-verification',
  'repairs',
  'shops',
])

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type, x-bucket, x-filename, x-folder',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

function json(status: number, body: unknown) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json' },
  })
}

function sanitizeFilename(name: string): string {
  const base = name.replace(/[^a-zA-Z0-9._-]+/g, '-').replace(/-+/g, '-').replace(/^-|-$/g, '')
  return base || 'file'
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors })
  if (req.method !== 'POST') return json(405, { error: 'Method not allowed' })

  try {
    const bucket = req.headers.get('x-bucket') || ''
    const filename = req.headers.get('x-filename') || 'upload.bin'
    const folder = (req.headers.get('x-folder') || 'uploads').replace(/^\/+|\/+$/g, '')
    const contentType = req.headers.get('content-type') || 'application/octet-stream'

    if (!BUCKETS.has(bucket)) {
      return json(400, { error: 'Invalid bucket' })
    }

    // Hosted secrets cannot start with SUPABASE_, so S3_* is checked first.
    const accessKeyId = Deno.env.get('S3_ACCESS_KEY_ID') || Deno.env.get('SUPABASE_S3_ACCESS_KEY_ID')
    const secretAccessKey =
      Deno.env.get('S3_SECRET_ACCESS_KEY') || Deno.env.get('SUPABASE_S3_SECRET_ACCESS_KEY')
    const endpoint = Deno.env.get('S3_ENDPOINT') || Deno.env.get('SUPABASE_S3_ENDPOINT')
    const region = Deno.env.get('S3_REGION') || Deno.env.get('SUPABASE_S3_REGION') || 'us-east-1'

    if (!accessKeyId || !secretAccessKey || !endpoint) {
      return json(500, { error: 'S3 credentials are not configured on the function' })
    }

    const bytes = new Uint8Array(await req.arrayBuffer())
    if (!bytes.length) return json(400, { error: 'Empty body' })

    const stamp = `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`
    const key = `${folder}/${stamp}-${sanitizeFilename(filename)}`

    const client = new S3Client({
      forcePathStyle: true,
      region,
      endpoint,
      credentials: { accessKeyId, secretAccessKey },
    })

    await client.send(
      new PutObjectCommand({
        Bucket: bucket,
        Key: key,
        Body: bytes,
        ContentType: contentType,
      }),
    )

    const url = await getSignedUrl(
      client,
      new GetObjectCommand({ Bucket: bucket, Key: key }),
      { expiresIn: 60 * 60 * 24 * 7 },
    )

    return json(200, { bucket, key, path: `${bucket}/${key}`, url })
  } catch (err) {
    const message = err instanceof Error ? err.message : 'Upload failed'
    console.error('[storage-upload]', err)
    return json(500, { error: message })
  }
})
