import { getSupabaseClient } from './supabase'

export const imageUrlTtlSeconds = 3600
const extensions = new Map([
  ['image/png', 'png'],
  ['image/jpeg', 'jpg'],
  ['image/webp', 'webp'],
])

export const imageTypes = [...extensions.keys()].join(',')

export function validateImage(file: File) {
  if (!extensions.has(file.type) || !file.size || file.size > 5 * 1024 * 1024)
    throw new Error('Choose a PNG, JPEG, or WebP image up to 5 MB.')
}

export async function uploadImage(bucket: string, file: File) {
  validateImage(file)
  const path = `${crypto.randomUUID()}.${extensions.get(file.type)}`
  const client = await getSupabaseClient()
  const { error } = await client.storage.from(bucket).upload(path, file)
  if (error) throw new Error('Unable to upload the image. Try saving again.')
  return path
}

export async function signedImageUrl(bucket: string, path: string) {
  const client = await getSupabaseClient()
  const { data, error } = await client.storage
    .from(bucket)
    .createSignedUrl(path, imageUrlTtlSeconds)
  if (error) throw error
  return data.signedUrl
}
