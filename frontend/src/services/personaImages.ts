import { getSupabaseClient } from './supabase'
import { signedImageUrl, uploadImage } from './imageStorage'

export {
  imageTypes as personaImageTypes,
  validateImage as validatePersonaImage,
  imageUrlTtlSeconds as personaImageUrlTtlSeconds,
} from './imageStorage'

export const uploadPersonaImage = (file: File) =>
  uploadImage('persona-images', file)
export const personaImageUrl = (path: string) =>
  signedImageUrl('persona-images', path)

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
