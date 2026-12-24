import { useI18n } from '@/i18n'

import type { HostedPhase } from './types'

/** This build ships without the Nous account: no sign-in door and no line pointing at one. */
export function HostedNotice({ phase }: { hasGuest?: boolean; phase: HostedPhase }) {
  const { t } = useI18n()

  if (phase !== 'unavailable') {
    return null
  }

  return <p className="shrink-0 text-[0.7rem] text-(--ui-text-tertiary)">{t.connectorsPage.page.managedUnavailable}</p>
}
