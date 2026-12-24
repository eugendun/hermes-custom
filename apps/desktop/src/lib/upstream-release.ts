// Upstream (official) Hermes releases.
//
// This fork publishes no update feed and never installs an official build: it only says that one
// exists, so a private build can follow upstream without being replaced by it. The check reads
// GitHub's latest-release endpoint (no token, no feed, no electron-updater involvement) and keeps
// its answer for six hours so opening Settings does not hammer the API.

export interface UpstreamRelease {
  tag: string
  url: string
  publishedAt: string
}

const LATEST_RELEASE_URL = 'https://api.github.com/repos/NousResearch/hermes-agent/releases/latest'
const CACHE_KEY = 'hermes:upstream-release:v1'
const NOTICE_KEY = 'hermes:upstream-release-notice-at:v1'
const CACHE_TTL_MS = 6 * 60 * 60 * 1000
const NOTICE_INTERVAL_MS = 24 * 60 * 60 * 1000

interface Cache {
  fetchedAt: number
  release: UpstreamRelease | null
}

/** The numeric parts of a version or tag: `v1.1.0` and `1.0.7 (2026.9.24)` both answer. */
export function versionParts(version: string): [number, number, number] | null {
  const match = /(\d+)\.(\d+)\.(\d+)/.exec(version)

  return match ? [Number(match[1]), Number(match[2]), Number(match[3])] : null
}

/** True when `tag` names a release newer than `current`. Unparseable input never claims an update. */
export function isNewerRelease(tag: string, current: string): boolean {
  const next = versionParts(tag)
  const held = versionParts(current)

  if (!next || !held) {
    return false
  }

  for (let index = 0; index < 3; index += 1) {
    if (next[index] !== held[index]) {
      return next[index] > held[index]
    }
  }

  return false
}

function readCache(): Cache | null {
  if (typeof localStorage === 'undefined') {
    return null
  }

  try {
    const raw = localStorage.getItem(CACHE_KEY)

    if (!raw) {
      return null
    }

    const parsed = JSON.parse(raw) as Cache

    return typeof parsed?.fetchedAt === 'number' ? parsed : null
  } catch {
    return null
  }
}

function writeCache(release: UpstreamRelease | null): void {
  if (typeof localStorage === 'undefined') {
    return
  }

  try {
    localStorage.setItem(CACHE_KEY, JSON.stringify({ fetchedAt: Date.now(), release }))
  } catch {
    // A full or disabled store only costs the cache, never the answer.
  }
}

/** The latest official release, or null when GitHub cannot be reached. Cached for six hours. */
export async function latestUpstreamRelease({ force = false }: { force?: boolean } = {}): Promise<UpstreamRelease | null> {
  const cached = readCache()

  if (!force && cached && Date.now() - cached.fetchedAt < CACHE_TTL_MS) {
    return cached.release
  }

  try {
    const response = await fetch(LATEST_RELEASE_URL, { headers: { Accept: 'application/vnd.github+json' } })

    if (!response.ok) {
      // A rate-limited or offline check keeps the previous answer rather than inventing "none".
      return cached?.release ?? null
    }

    const body = (await response.json()) as { tag_name?: unknown; html_url?: unknown; published_at?: unknown }
    const tag = typeof body.tag_name === 'string' ? body.tag_name : null

    if (!tag) {
      return cached?.release ?? null
    }

    const release: UpstreamRelease = {
      tag,
      url: typeof body.html_url === 'string' ? body.html_url : `https://github.com/NousResearch/hermes-agent/releases/tag/${tag}`,
      publishedAt: typeof body.published_at === 'string' ? body.published_at : ''
    }

    writeCache(release)

    return release
  } catch {
    return cached?.release ?? null
  }
}

/** One desktop notice per day at most, and never for a build that is already current. */
export function upstreamNoticeDue(now: number = Date.now()): boolean {
  if (typeof localStorage === 'undefined') {
    return false
  }

  try {
    const raw = localStorage.getItem(NOTICE_KEY)
    const shownAt = raw ? Number(raw) : 0

    return !Number.isFinite(shownAt) || now - shownAt >= NOTICE_INTERVAL_MS
  } catch {
    return false
  }
}

export function markUpstreamNoticeShown(now: number = Date.now()): void {
  if (typeof localStorage === 'undefined') {
    return
  }

  try {
    localStorage.setItem(NOTICE_KEY, String(now))
  } catch {
    // Nothing to do: the worst case is one extra notice.
  }
}
