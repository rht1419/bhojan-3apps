import * as fs from 'fs'
import * as path from 'path'
import { test as base, expect } from '@playwright/test'

interface TestState {
  tenantId: string
  siteId: string
  secondSiteId: string
  adminId: string
  guestId: string
  userId: string
  vendorUserId: string
  vendorId: string
  categoryId: string
  itemId: string
  mappingId: string
  promotionId: string
  adminToken: string
  guestToken: string
  userToken: string
}

function loadState(): TestState {
  const statePath = path.resolve(__dirname, '../.test-state.json')
  if (!fs.existsSync(statePath)) {
    throw new Error('.test-state.json not found — run npx playwright test (global setup creates it)')
  }
  return JSON.parse(fs.readFileSync(statePath, 'utf-8')) as TestState
}

const state = loadState()

type AuthRole = 'admin' | 'user' | 'guest'

type BhojanFixtures = {
  state: TestState
  authHeaders: (role: AuthRole) => Record<string, string>
}

export const test = base.extend<BhojanFixtures>({
  state: async ({}, use) => {
    await use(state)
  },

  authHeaders: async ({}, use) => {
    const headers = (role: AuthRole): Record<string, string> => ({
      Authorization: `Bearer ${state[`${role}Token`]}`,
      'Content-Type': 'application/json',
    })
    await use(headers)
  },
})

export { expect }
export type { TestState }
