import { signedImageUrl, uploadImage } from './imageStorage'
import { getSupabaseClient } from './supabase'

const bucket = 'scenario-images'
export const uploadScenarioImage = (file: File) => uploadImage(bucket, file)
export const scenarioImageUrl = (path: string) => signedImageUrl(bucket, path)

export async function loadScenarioImage(scenarioId: string, versionId: string) {
  const client = await getSupabaseClient()
  const { data, error } = await client
    .from('scenarios')
    .select('image_path')
    .eq('scenario_id', scenarioId)
    .eq('version_id', versionId)
    .maybeSingle()
  if (error) throw error
  return typeof data?.image_path === 'string'
    ? scenarioImageUrl(data.image_path)
    : null
}
