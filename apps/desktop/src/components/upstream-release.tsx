import { useStore } from '@nanostores/react'
import { type ReactElement, useEffect, useState } from 'react'

import { Button } from '@/components/ui/button'
import { openExternalLink } from '@/lib/external-link'
import { ExternalLink } from '@/lib/icons'
import {
  isNewerRelease,
  latestUpstreamRelease,
  markUpstreamNoticeShown,
  upstreamNoticeDue,
  type UpstreamRelease
} from '@/lib/upstream-release'
import { notify } from '@/store/notifications'
import { $desktopVersion } from '@/store/updates'

import { ListRow } from '../app/settings/primitives'

/** The version this build is based on: the runtime's own, whatever the surface calls it. */
function heldVersion(version: { appVersion: string; backendVersion?: string; clientVersion?: string } | null): string | null {
  if (!version) {
    return null
  }

  return version.backendVersion || version.clientVersion || version.appVersion || null
}

function releaseNotes(release: UpstreamRelease | null): ReactElement | null {
  if (!release) {
    return null
  }

  return (
    <Button
      onClick={() => void openExternalLink(release.url)}
      size="xs"
      type="button"
      variant="text"
    >
      Release notes
      <ExternalLink className="size-3.5" />
    </Button>
  )
}

type State =
  | { kind: 'checking' }
  | { kind: 'current'; release: UpstreamRelease | null }
  | { kind: 'newer'; release: UpstreamRelease }
  | { kind: 'unknown' }

/**
 * About ▸ Updates: what the official Hermes has released, and that this build will not install it.
 * The fork has no feed of its own, so this row is the only place an upstream release shows up.
 */
export function UpstreamReleaseRow(): ReactElement {
  const version = useStore($desktopVersion)
  const [state, setState] = useState<State>({ kind: 'checking' })
  const current = heldVersion(version)

  useEffect(() => {
    let alive = true

    void latestUpstreamRelease().then(release => {
      if (!alive) {
        return
      }

      if (!release) {
        setState({ kind: 'unknown' })

        return
      }

      setState(current && isNewerRelease(release.tag, current) ? { kind: 'newer', release } : { kind: 'current', release })
    })

    return () => {
      alive = false
    }
  }, [current])

  const release = state.kind === 'newer' || state.kind === 'current' ? state.release : null
  const description =
    state.kind === 'checking'
      ? 'Checking the official releases…'
      : state.kind === 'unknown'
        ? 'The official release list could not be read. No update is installed by this build either way.'
        : state.kind === 'newer'
          ? `Official Hermes ${state.release.tag} is out. You are on ${current ?? 'an older build'} — this build never installs the official one.`
          : `No newer official release than ${current ?? 'this build'}.`

  return (
    <ListRow
      action={releaseNotes(release)}
      description={description}
      title={
        <span className="flex items-center gap-2">
          Official Hermes
          {state.kind === 'newer' && (
            <span className="rounded-full bg-(--ui-fill-secondary) px-2 py-0.5 text-[0.625rem] font-medium uppercase tracking-wider text-(--ui-text-secondary)">
              Update available
            </span>
          )}
        </span>
      }
    />
  )
}

/**
 * One toast per day when the official build has moved on. Mounted with the app's other overlays so
 * it runs once for the main window, and never while the window is an auxiliary one.
 */
export function UpstreamReleaseNotice(): null {
  const version = useStore($desktopVersion)
  const current = heldVersion(version)

  useEffect(() => {
    if (!current || !upstreamNoticeDue()) {
      return
    }

    let alive = true

    void latestUpstreamRelease().then(release => {
      if (!alive || !release || !isNewerRelease(release.tag, current)) {
        return
      }

      markUpstreamNoticeShown()
      notify({
        action: { label: 'Release notes', onClick: () => void openExternalLink(release.url) },
        id: 'upstream-release-available',
        kind: 'info',
        message: `Official Hermes ${release.tag} is out. This build keeps running as it is — open Settings ▸ About for the release.`,
        title: 'Hermes update available upstream'
      })
    })

    return () => {
      alive = false
    }
  }, [current])

  return null
}
