/**
 * Admin Tenant-Vendor Mapping — EP-72, 73, 74, 75, 76
 *
 * Runs against a live backend (http://localhost:3000 by default).
 * Start the server before running: npm run start:dev
 */

import { test, expect } from '../fixtures/index.js'

test.describe('EP-72 GET /admin/tenants/:id/vendors', () => {
  test('returns assigned vendors with mapping info', async ({ request, state, authHeaders }) => {
    const res = await request.get(`/admin/tenants/${state.tenantId}/vendors`, {
      headers: authHeaders('admin'),
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(Array.isArray(body.data)).toBe(true)

    const mapped = body.data.find((v: { vendor_id: string }) => v.vendor_id === state.vendorId)
    expect(mapped).toBeDefined()
    expect(mapped).toHaveProperty('display_order')
    expect(mapped).toHaveProperty('is_featured')
    expect(mapped).toHaveProperty('is_visible')
  })

  test('rejects non-admin (403)', async ({ request, state, authHeaders }) => {
    const res = await request.get(`/admin/tenants/${state.tenantId}/vendors`, {
      headers: authHeaders('user'),
    })
    expect(res.status()).toBe(403)
  })
})

test.describe('EP-73 GET /admin/tenants/:id/vendors/unassigned', () => {
  test('returns vendors not yet assigned to this tenant', async ({ request, state, authHeaders }) => {
    const res = await request.get(`/admin/tenants/${state.tenantId}/vendors/unassigned`, {
      headers: authHeaders('admin'),
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(Array.isArray(body.data)).toBe(true)

    // The seeded vendor IS assigned, so should NOT appear in unassigned list
    const found = body.data.find((v: { vendor_id: string }) => v.vendor_id === state.vendorId)
    expect(found).toBeUndefined()
  })
})

test.describe('EP-74/75/76 Mapping create-update-delete', () => {
  let newMappingId: string

  test('EP-74 creates a mapping (201)', async ({ request, state, authHeaders }) => {
    const res = await request.post('/admin/tenant-vendor-mapping', {
      headers: authHeaders('admin'),
      data: {
        tenant_id: state.tenantId,
        site_id: state.secondSiteId,
        vendor_profile_id: state.vendorId,
        is_visible: true,
        display_order: 0,
      },
    })
    expect(res.status()).toBe(201)

    const body = await res.json()
    expect(body.success).toBe(true)
    newMappingId = body.data.id as string
    expect(newMappingId).toBeTruthy()
  })

  test('EP-74 rejects duplicate mapping (400/409)', async ({ request, state, authHeaders }) => {
    // Try creating the exact same mapping again
    const res = await request.post('/admin/tenant-vendor-mapping', {
      headers: authHeaders('admin'),
      data: {
        tenant_id: state.tenantId,
        site_id: state.siteId,
        vendor_profile_id: state.vendorId,
      },
    })
    expect([400, 409]).toContain(res.status())
  })

  test('EP-75 updates display_order and hides vendor (200)', async ({ request, authHeaders }) => {
    test.skip(!newMappingId, 'depends on EP-74 creating a mapping')
    const res = await request.patch(`/admin/tenant-vendor-mapping/${newMappingId}`, {
      headers: authHeaders('admin'),
      data: { is_visible: false, display_order: 5 },
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-75 rejects non-admin (403)', async ({ request, authHeaders }) => {
    test.skip(!newMappingId, 'depends on EP-74 creating a mapping')
    const res = await request.patch(`/admin/tenant-vendor-mapping/${newMappingId}`, {
      headers: authHeaders('user'),
      data: { display_order: 1 },
    })
    expect(res.status()).toBe(403)
  })

  test('EP-76 deletes the mapping (200)', async ({ request, authHeaders }) => {
    test.skip(!newMappingId, 'depends on EP-74 creating a mapping')
    const res = await request.delete(`/admin/tenant-vendor-mapping/${newMappingId}`, {
      headers: authHeaders('admin'),
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-76 returns 404 for unknown mapping', async ({ request, authHeaders }) => {
    const res = await request.delete(
      '/admin/tenant-vendor-mapping/00000000-0000-0000-0000-000000000000',
      { headers: authHeaders('admin') },
    )
    expect(res.status()).toBe(404)
  })
})

test.describe('EP-84 PATCH /admin/vendors/:id (platform visibility)', () => {
  test('suspends vendor platform-wide (200)', async ({ request, state, authHeaders }) => {
    const res = await request.patch(`/admin/vendors/${state.vendorUserId}`, {
      headers: authHeaders('admin'),
      data: { is_active: false },
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('reactivates vendor (200)', async ({ request, state, authHeaders }) => {
    const res = await request.patch(`/admin/vendors/${state.vendorUserId}`, {
      headers: authHeaders('admin'),
      data: { is_active: true },
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })
})
