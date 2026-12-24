import type { ComponentProps } from 'react'

import { DesktopInstallOverlay } from '@/components/desktop-install-overlay'
import { DesktopOnboardingOverlay } from '@/components/onboarding'
import { OnboardingEnd } from '@/components/onboarding/onboarding-end'
import { SharedMetricsConsentDialog } from '@/components/shared-metrics/consent-dialog'
import { UpstreamReleaseNotice } from '@/components/upstream-release'
import { isAuxiliaryWindow } from '@/store/windows'

type MainWindowOverlaysProps = Pick<
  ComponentProps<typeof DesktopOnboardingOverlay>,
  'enabled' | 'profile' | 'requestGateway' | 'onCompleted'
> & {
  /** Kept for API compatibility with callers; the Nous free-tier sign-in dialog is not part of this build. */
  onSelectModel?: unknown
}

/** App-level prompts stay available even when the user hides all shell chrome. */
export function MainWindowOverlays({ enabled, profile, requestGateway, onCompleted }: MainWindowOverlaysProps) {
  if (isAuxiliaryWindow()) {
    return null
  }

  return (
    <>
      <DesktopInstallOverlay />
      <DesktopOnboardingOverlay
        enabled={enabled}
        onCompleted={onCompleted}
        profile={profile}
        requestGateway={requestGateway}
      />
      <OnboardingEnd />
      <SharedMetricsConsentDialog enabled={enabled} profile={profile} />
      <UpstreamReleaseNotice />
    </>
  )
}
