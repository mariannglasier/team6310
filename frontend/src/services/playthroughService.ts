import {
  ensureIndividualSession,
  individualPlayerId,
  IndividualSessionError,
} from './individualSession'
import { getSupabaseClient } from './supabase'

class HouseholdEditionChanged extends Error {
  override name = 'HouseholdEditionChanged'
}

// The RPC derives ownership, edition, and balance; only the persona ID is sent.
export async function createIndividualPlaythrough(
  personaId: string,
): Promise<string> {
  try {
    await ensureIndividualSession()
    const client = await getSupabaseClient()
    const owner = await individualPlayerId()
    const { data, error } = await client.rpc('start_individual_playthrough', {
      p_persona_id: personaId,
    })
    if (error?.message === 'Persona is not available')
      throw new HouseholdEditionChanged(
        'The available households changed. Choose a household again.',
      )
    if (error || typeof data !== 'string' || !data.trim())
      throw new Error('Creation failed', { cause: error })
    try {
      localStorage.setItem(`cac-employment-v1:${owner}:run`, data)
    } catch {
      /* Recovery chooser can recover this run without creating another. */
    }
    return data
  } catch (error) {
    if (
      error instanceof IndividualSessionError ||
      error instanceof HouseholdEditionChanged
    )
      throw error
    throw new Error(
      'Unable to confirm playthrough creation. Please contact the facilitator before retrying; a record may already have been created.',
      { cause: error },
    )
  }
}
