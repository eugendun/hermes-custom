import { cleanup, render, screen, waitFor } from '@testing-library/react'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import type { DesktopVersionInfo } from '@/global'
import { $desktopVersion } from '@/store/updates'

import { UpstreamReleaseRow } from './upstream-release'

const version = (value: string): DesktopVersionInfo =>
  ({ appVersion: value, backendVersion: value, electronVersion: '44.10.2', hermesRoot: '/tmp', nodeVersion: '26', platform: 'darwin' }) as DesktopVersionInfo

const release = (tag: string) => ({
  html_url: `https://github.com/NousResearch/hermes-agent/releases/tag/${tag}`,
  published_at: '2026-12-23T20:36:48Z',
  tag_name: tag
})

describe('UpstreamReleaseRow', () => {
  beforeEach(() => {
    localStorage.clear()
    vi.stubGlobal(
      'fetch',
      vi.fn(async () => new Response(JSON.stringify(release('v1.1.0')), { status: 200 }))
    )
  })

  afterEach(() => {
    cleanup()
    vi.unstubAllGlobals()
  })

  it('names the newer official release and offers its notes, never an install', async () => {
    $desktopVersion.set(version('1.0.7'))

    render(<UpstreamReleaseRow />)

    await waitFor(() => expect(screen.getByText(/Official Hermes v1\.1\.0 is out/)).toBeTruthy())
    expect(screen.getByText('Update available')).toBeTruthy()
    expect(screen.getByRole('button', { name: /Release notes/ })).toBeTruthy()
    expect(screen.queryByRole('button', { name: /Install|Update Hermes|Download/i })).toBeNull()
  })

  it('says so when the running build is already current', async () => {
    $desktopVersion.set(version('1.1.0'))

    render(<UpstreamReleaseRow />)

    await waitFor(() => expect(screen.getByText(/No newer official release than 1\.1\.0/)).toBeTruthy())
    expect(screen.queryByText('Update available')).toBeNull()
  })
})
