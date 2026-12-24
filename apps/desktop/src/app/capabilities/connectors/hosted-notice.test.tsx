import { cleanup, render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it } from 'vitest'

import { HostedNotice } from './hosted-notice'

afterEach(() => {
  cleanup()
})

describe('the Connectors line in a build without the Nous account', () => {
  it('offers no sign-in door and stays silent for a guest', () => {
    const { container } = render(<HostedNotice hasGuest phase="ready" />)

    expect(container.textContent).toBe('')
    expect(screen.queryByRole('button', { name: 'Sign in' })).toBeNull()
  })

  it('still explains a managed connector that is unavailable', () => {
    render(<HostedNotice hasGuest={false} phase="unavailable" />)

    expect(screen.getByText('Managed apps are not available for this account yet.')).toBeTruthy()
  })
})
