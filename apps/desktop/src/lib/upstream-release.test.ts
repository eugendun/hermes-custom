import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import {
  isNewerRelease,
  latestUpstreamRelease,
  markUpstreamNoticeShown,
  upstreamNoticeDue,
  versionParts
} from './upstream-release'

const release = (tag: string) => ({
  html_url: `https://github.com/NousResearch/hermes-agent/releases/tag/${tag}`,
  published_at: '2026-12-23T20:36:48Z',
  tag_name: tag
})

/** The ui-node project has no DOM: the module only needs the Storage shape it uses. */
function memoryStorage(): Storage {
  const entries = new Map<string, string>()

  return {
    clear: () => entries.clear(),
    getItem: (key: string) => entries.get(key) ?? null,
    key: (index: number) => [...entries.keys()][index] ?? null,
    get length() {
      return entries.size
    },
    removeItem: (key: string) => void entries.delete(key),
    setItem: (key: string, value: string) => void entries.set(key, String(value))
  }
}

beforeEach(() => {
  vi.stubGlobal('localStorage', memoryStorage())
})

afterEach(() => {
  vi.unstubAllGlobals()
})

describe('upstream release comparison', () => {
  it('reads the numbers out of tags and runtime versions alike', () => {
    expect(versionParts('v1.1.0')).toEqual([1, 1, 0])
    expect(versionParts('Hermes Agent v1.0.7 (2026.9.24) · stable')).toEqual([1, 0, 7])
    expect(versionParts('no numbers here')).toBeNull()
  })

  it('claims an update only for a strictly newer release', () => {
    expect(isNewerRelease('v1.1.0', '1.0.7')).toBe(true)
    expect(isNewerRelease('v1.0.7', '1.0.7')).toBe(false)
    expect(isNewerRelease('v1.0.6', '1.0.7')).toBe(false)
    expect(isNewerRelease('v2.0.0', '1.99.99')).toBe(true)
    expect(isNewerRelease('nightly', '1.0.7')).toBe(false)
    expect(isNewerRelease('v1.1.0', '')).toBe(false)
  })
})

describe('latestUpstreamRelease', () => {
  beforeEach(() => {
    localStorage.clear()
  })

  afterEach(() => {
    vi.unstubAllGlobals()
    vi.useRealTimers()
  })

  it('asks GitHub once and answers from the cache for six hours', async () => {
    const fetchMock = vi.fn(async () => new Response(JSON.stringify(release('v1.1.0')), { status: 200 }))
    vi.stubGlobal('fetch', fetchMock)

    expect(await latestUpstreamRelease()).toEqual({
      publishedAt: '2026-12-23T20:36:48Z',
      tag: 'v1.1.0',
      url: 'https://github.com/NousResearch/hermes-agent/releases/tag/v1.1.0'
    })
    expect(await latestUpstreamRelease()).toMatchObject({ tag: 'v1.1.0' })
    expect(fetchMock).toHaveBeenCalledTimes(1)
  })

  it('keeps the previous answer when a later check is refused', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => new Response(JSON.stringify(release('v1.1.0')), { status: 200 })))
    await latestUpstreamRelease()

    vi.stubGlobal('fetch', vi.fn(async () => new Response('rate limited', { status: 403 })))

    expect(await latestUpstreamRelease({ force: true })).toMatchObject({ tag: 'v1.1.0' })
  })

  it('answers null when nothing was ever read and the network is gone', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn(async () => {
        throw new Error('offline')
      })
    )

    expect(await latestUpstreamRelease()).toBeNull()
  })
})

describe('upstream notice throttle', () => {
  beforeEach(() => {
    localStorage.clear()
  })

  it('is due until it is marked, then not again for a day', () => {
    const now = 1_000_000_000_000

    expect(upstreamNoticeDue(now)).toBe(true)
    markUpstreamNoticeShown(now)
    expect(upstreamNoticeDue(now + 60_000)).toBe(false)
    expect(upstreamNoticeDue(now + 24 * 60 * 60 * 1000)).toBe(true)
  })
})
