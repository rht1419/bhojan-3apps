/**
 * Location & Site Layer — EP-95, 96, 97, 98, 99, 100, 101
 *
 * Runs against a live backend (http://localhost:3000 by default).
 * Start the server before running: npm run start:dev
 */

import { test, expect } from '../fixtures/index.js'

test.describe('EP-96 GET /tenants/:tenantId/sites', () => {
  test('returns site list with vendor count', async ({ request, state }) => {
    const res = await request.get(`/tenants/${state.tenantId}/sites`)
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(Array.isArray(body.data.data)).toBe(true)

    const seededSite = body.data.data.find((s: { id: string }) => s.id === state.siteId)
    expect(seededSite).toBeDefined()
    expect(seededSite).toHaveProperty('vendor_count')
  })

  test('returns 404 for unknown tenant', async ({ request }) => {
    const res = await request.get('/tenants/00000000-0000-0000-0000-000000000000/sites')
    expect(res.status()).toBe(404)
  })
})

test.describe('EP-99/100/101 Admin site CRUD', () => {
  let createdSiteId: string

  test('EP-99 creates a site (201)', async ({ request, state, authHeaders }) => {
    const res = await request.post(`/admin/tenants/${state.tenantId}/sites`, {
      headers: authHeaders('admin'),
      data: { name: `PW B9 ${Date.now()}`, city: 'Pune', building: 'B9', display_order: 10 },
    })
    expect(res.status()).toBe(201)

    const body = await res.json()
    expect(body.success).toBe(true)
    createdSiteId = (body.data.id ?? body.data?.data?.id) as string
    expect(createdSiteId).toBeTruthy()
  })

  test('EP-100 updates the site (200)', async ({ request, state, authHeaders }) => {
    test.skip(!createdSiteId, 'depends on EP-99 creating a site first')
    const res = await request.patch(`/admin/tenants/${state.tenantId}/sites/${createdSiteId}`, {
      headers: authHeaders('admin'),
      data: { floor: '3rd Floor', display_order: 5 },
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-101 deactivates the site (200)', async ({ request, state, authHeaders }) => {
    test.skip(!createdSiteId, 'depends on EP-99 creating a site first')
    const res = await request.delete(`/admin/tenants/${state.tenantId}/sites/${createdSiteId}`, {
      headers: authHeaders('admin'),
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-99 rejects duplicate site name (400/409)', async ({ request, state, authHeaders }) => {
    const uniqueName = `Dup Test ${Date.now()}`

    // First creation succeeds
    const first = await request.post(`/admin/tenants/${state.tenantId}/sites`, {
      headers: authHeaders('admin'),
      data: { name: uniqueName },
    })
    expect(first.status()).toBe(201)

    // Second creation with the same name must fail
    const second = await request.post(`/admin/tenants/${state.tenantId}/sites`, {
      headers: authHeaders('admin'),
      data: { name: uniqueName },
    })
    expect([400, 409]).toContain(second.status())
  })

  test('EP-99 rejects non-admin token (403)', async ({ request, state, authHeaders }) => {
    const res = await request.post(`/admin/tenants/${state.tenantId}/sites`, {
      headers: authHeaders('user'),
      data: { name: 'Should Fail' },
    })
    expect(res.status()).toBe(403)
  })
})

test.describe('EP-97 GET /tenants/:tenantId/sites/:siteId/vendors (primary vendor list)', () => {
  test('returns site + vendors with subsidy_badge for USER', async ({ request, state, authHeaders }) => {
    const res = await request.get(`/tenants/${state.tenantId}/sites/${state.siteId}/vendors`, {
      headers: authHeaders('user'),
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(Array.isArray(body.data.data.vendors)).toBe(true)
    expect(body.data.data).toHaveProperty('site')

    // Service returns vendor_profile_id (not id) — same mapVendorRow as EP-50
    const vendor = body.data.data.vendors.find(
      (v: { vendor_profile_id: string }) => v.vendor_profile_id === state.vendorId,
    )
    expect(vendor).toBeDefined()
    expect(vendor).toHaveProperty('subsidy_badge')
  })

  test('returns subsidy_badge with applicable=false for GUEST', async ({ request, state, authHeaders }) => {
    const res = await request.get(`/tenants/${state.tenantId}/sites/${state.siteId}/vendors`, {
      headers: authHeaders('guest'),
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    const vendor = body.data.data.vendors.find(
      (v: { vendor_profile_id: string }) => v.vendor_profile_id === state.vendorId,
    )
    expect(vendor?.subsidy_badge?.applicable).toBe(false)
  })

  test('returns 404 for unknown site', async ({ request, state, authHeaders }) => {
    const res = await request.get(
      `/tenants/${state.tenantId}/sites/00000000-0000-0000-0000-000000000000/vendors`,
      { headers: authHeaders('user') },
    )
    expect(res.status()).toBe(404)
  })
})

// A fake tenant UUID that will never exist in the DB — used to trigger the employee tenant lock
// before it reaches any DB lookup (assertEmployeeTenantAllowed fires first).
// Must be a valid v4 UUID (version nibble = 4, variant nibble = 8/9/a/b) so it passes the
// @IsUUID() DTO validation and reaches the service-level guard.
const DIFFERENT_TENANT = '11111111-1111-4111-8111-111111111111'

test.describe('EP-98/95 Profile default location + default tenant', () => {
  // ── Guest (no employee restriction) ──────────────────────────────────────

  test('EP-98 GUEST sets default location (200)', async ({ request, state, authHeaders }) => {
    const res = await request.patch('/auth/profile/default-location', {
      headers: authHeaders('guest'),
      data: { tenant_id: state.tenantId, site_id: state.siteId, vendor_profile_id: state.vendorId },
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(body.data).toHaveProperty('default_tenant_id', state.tenantId)
    expect(body.data).toHaveProperty('default_site_id', state.siteId)
  })

  test('EP-95b reads back default_tenant_id (200)', async ({ request, authHeaders }) => {
    const res = await request.get('/discovery/default-tenant', {
      headers: authHeaders('guest'),
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-98 rejects invalid site for tenant (400/404)', async ({ request, state, authHeaders }) => {
    const res = await request.patch('/auth/profile/default-location', {
      headers: authHeaders('guest'),
      data: {
        tenant_id: state.tenantId,
        site_id: '00000000-0000-0000-0000-000000000000',
      },
    })
    expect([400, 404]).toContain(res.status())
  })

  test('EP-98 requires authentication (401)', async ({ request, state }) => {
    const res = await request.patch('/auth/profile/default-location', {
      data: { tenant_id: state.tenantId, site_id: state.siteId },
    })
    expect(res.status()).toBe(401)
  })

  // ── Employee tenant lock (EP-95 + EP-98) ─────────────────────────────────
  // userToken has is_employee:true + tenant_id = state.tenantId

  test('EP-95 EMPLOYEE sets default tenant to SAME tenant (200)', async ({ request, state, authHeaders }) => {
    const res = await request.patch('/auth/profile/default-tenant', {
      headers: authHeaders('user'),
      data: { tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-95 EMPLOYEE blocked from switching to DIFFERENT tenant (403)', async ({ request, authHeaders }) => {
    const res = await request.patch('/auth/profile/default-tenant', {
      headers: authHeaders('user'),
      data: { tenant_id: DIFFERENT_TENANT },
    })
    expect(res.status()).toBe(403)

    const body = await res.json()
    expect(body.error?.code ?? body.code).toBe('EMPLOYEE_TENANT_LOCKED')
  })

  test('EP-98 EMPLOYEE sets default location within SAME tenant (200)', async ({ request, state, authHeaders }) => {
    const res = await request.patch('/auth/profile/default-location', {
      headers: authHeaders('user'),
      data: { tenant_id: state.tenantId, site_id: state.siteId },
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-98 EMPLOYEE blocked from setting location in DIFFERENT tenant (403)', async ({ request, state, authHeaders }) => {
    const res = await request.patch('/auth/profile/default-location', {
      headers: authHeaders('user'),
      data: { tenant_id: DIFFERENT_TENANT, site_id: state.siteId },
    })
    expect(res.status()).toBe(403)

    const body = await res.json()
    expect(body.error?.code ?? body.code).toBe('EMPLOYEE_TENANT_LOCKED')
  })
})
