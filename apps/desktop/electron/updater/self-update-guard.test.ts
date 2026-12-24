import assert from 'node:assert/strict'

import { test } from 'vitest'

import { OFFICIAL_APP_ID, selfUpdateAllowed } from './self-update-guard'

test('only the official build may replace itself', (): void => {
  assert.equal(selfUpdateAllowed({ appId: OFFICIAL_APP_ID }), true)
  assert.equal(selfUpdateAllowed({ appId: 'dev.eugen.hermes-custom' }), false)
  assert.equal(selfUpdateAllowed({ appId: 'com.nousresearch.hermes-light' }), false)
  assert.equal(selfUpdateAllowed({ appId: '' }), false)
})
