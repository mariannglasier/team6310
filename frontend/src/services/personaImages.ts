import { getSupabaseClient } from './supabase'

const bucket = 'persona-images'
const extensions = new Map([
  ['image/png', 'png'],
  ['image/jpeg', 'jpg'],
  ['image/webp', 'webp'],
])
const signedUrlTtlSeconds = 3600
const signedUrlCacheMs = 50 * 60 * 1000
const signedUrlCache = new Map<string, { url: string; expiresAt: number }>()
const signedUrlInflight = new Map<string, Promise<string>>()

export const personaImageTypes = [...extensions.keys()].join(',')

export function validatePersonaImage(file: File) {
  if (!extensions.has(file.type) || !file.size || file.size > 5 * 1024 * 1024)
    throw new Error('Choose a PNG, JPEG, or WebP image up to 5 MB.')
}

export async function uploadPersonaImage(file: File) {
  validatePersonaImage(file)
  const path = `${crypto.randomUUID()}.${extensions.get(file.type)}`
  const client = await getSupabaseClient()
  const { error } = await client.storage.from(bucket).upload(path, file)
  if (error)
    throw new Error('Unable to upload the persona image. Try saving again.')
  return path
}

export async function personaImageUrl(path: string) {
  const cached = signedUrlCache.get(path)
  if (cached && cached.expiresAt > Date.now()) return cached.url
  const inflight = signedUrlInflight.get(path)
  if (inflight) return inflight

  const request = (async () => {
    const client = await getSupabaseClient()
    const { data, error } = await client.storage
      .from(bucket)
      .createSignedUrl(path, signedUrlTtlSeconds)
    if (error) throw error
    signedUrlCache.set(path, {
      url: data.signedUrl,
      expiresAt: Date.now() + signedUrlCacheMs,
    })
    return data.signedUrl
  })()

  signedUrlInflight.set(path, request)
  try {
    return await request
  } finally {
    signedUrlInflight.delete(path)
  }
}

export async function loadPersonaAppearance(
  personaId: string,
  versionId: string,
) {
  const client = await getSupabaseClient()
  const { data, error } = await client
    .from('personas')
    .select('image_path,tone')
    .eq('persona_id', personaId)
    .eq('version_id', versionId)
    .maybeSingle()
  if (error) throw error
  return data
}
