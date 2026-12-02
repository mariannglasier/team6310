import { avatarKey } from './avatars'

// Approved descriptions read "Name — Tagline. Rest of the profile." Split them for
// display only; anything that does not match is shown unchanged.
export function splitDescription(
  name: string,
  description: string,
): { tagline: string | null; body: string } {
  const escaped = name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
  const match = new RegExp(
    `^${escaped}\\s+[—–-]\\s+([^.]+)\\.\\s*(.*)$`,
    's',
  ).exec(description.trim())
  return match
    ? { tagline: match[1], body: match[2] }
    : { tagline: null, body: description }
}
const householdDefaults = {
  alex: {
    age: '23',
    housing: 'Shared apartment',
    household: 'lives with his roommate',
  },
  jordan: {
    age: '34',
    housing: 'Two-bedroom apartment',
    household: 'lives with her 5 year old daughter, Maya',
  },
  patricia: {
    age: '58',
    housing: 'One-bedroom apartment',
    household: 'lives alone',
  },
  sofia: {
    age: '38',
    housing: 'Two-bedroom apartment',
    household: 'lives with her spouse, Avi',
  },
  generic: {},
} satisfies Record<
  string,
  { age?: string; housing?: string; household?: string }
>

export function householdProfile(name: string, description: string) {
  const defaults: { age?: string; housing?: string; household?: string } =
    householdDefaults[avatarKey(name)]
  const fields = new Map<string, string>()
  const narrative: string[] = []
  let inCircumstance = false
  const { body } = splitDescription(name, description)

  for (const line of body.split(/\r?\n/)) {
    const field =
      !inCircumstance &&
      /^(age|housing|household|starting balance|circumstance)\s*:\s*(.*)$/i.exec(
        line.trim(),
      )
    if (!field) {
      narrative.push(line)
      continue
    }
    const [, label, value] = field
    if (label.toLowerCase() === 'circumstance') {
      inCircumstance = true
      narrative.push(value)
    } else if (value) {
      fields.set(label.toLowerCase(), value)
    }
  }

  return {
    age: fields.get('age') ?? defaults.age,
    housing:
      defaults.housing ?? fields.get('housing')?.replace(/\s*\([^)]*\)$/, ''),
    household: fields.get('household') ?? defaults.household,
    circumstance: narrative.join('\n').trim(),
  }
}
