/**
 * Build flags for this private fork.
 *
 * `SELF_UPDATES_DISABLED` is the reason this file exists: a source-checkout build updates by
 * running `hermes update` and then swapping the bundle it was launched from. In this fork that
 * replaced /Applications/Hermes Custom.app with the official build — the app "updated itself"
 * out of existence. Removing the release feed (`channel: null`) was not enough, because the
 * source path does not read a feed at all.
 *
 * Official releases are still announced, by `lib/upstream-release.ts` — a notice, never an install.
 */
export const SELF_UPDATES_DISABLED = true

let override: boolean | null = null

/** Test seam: force the answer for a suite that exercises the upstream update surfaces. */
export function setSelfUpdatesAllowedForTest(value: boolean | null): void {
  override = value
}

/** True when this build may look for and apply updates to itself. */
export function selfUpdatesAllowed(): boolean {
  return override ?? !SELF_UPDATES_DISABLED
}
