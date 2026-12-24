import type { ProductIdentity } from '../product-identity'

/** The official build's identity. Only that build may replace itself with a rebuilt one. */
export const OFFICIAL_APP_ID = 'com.nousresearch.hermes'

/**
 * Whether this build may apply an update to itself.
 *
 * A source-checkout update runs `hermes update` and then swaps the bundle the app was launched
 * from. For a private fork that is destructive: it replaced /Applications/Hermes Custom.app with
 * the official build. The renderer hides and blocks the affordance; this is the stop that holds
 * even when a renderer path, a deep link or a stale window asks anyway.
 */
export function selfUpdateAllowed(identity: Pick<ProductIdentity, 'appId'>): boolean {
  return identity.appId === OFFICIAL_APP_ID
}
