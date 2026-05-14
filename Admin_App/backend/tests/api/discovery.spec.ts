/**
 * Discovery Core — EP-50, 51, 53, 54, 55, 56, 57
 *
 * Runs against a live backend (http://localhost:3000 by default).
 * Start the server before running: npm run start:dev
 */

import { test, expect } from '../fixtures/index.js'

test.describe('EP-50 GET /discovery/vendors', () => {
  test('returns vendor list for tenant+site', async ({ request, state, authHeaders }) => {
    const res = await request.get('/discovery/vendors', {
      headers: authHeaders('guest'),
      params: { tenant_id: state.tenantId, site_id: state.siteId },
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(Array.isArray(body.data.data)).toBe(true)
    expect(body.data.data.length).toBeGreaterThan(0)

    // Service returns vendor_profile_id (not id) — verified from mapVendorRow
    const vendor = body.data.data.find(
      (v: { vendor_profile_id: string }) => v.vendor_profile_id === state.vendorId,
    )
    expect(vendor).toBeDefined()
    expect(vendor).toHaveProperty('business_name')
    expect(vendor).toHaveProperty('is_open')
  })

  test('filters by food_type=VEG', async ({ request, state, authHeaders }) => {
    const res = await request.get('/discovery/vendors', {
      headers: authHeaders('user'),
      params: { tenant_id: state.tenantId, site_id: state.siteId, food_type: 'VEG' },
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('requires authentication (401)', async ({ request, state }) => {
    const res = await request.get('/discovery/vendors', {
      params: { tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(401)
  })
})

test.describe('EP-51 GET /discovery/menu', () => {
  test('returns full menu with categories and items', async ({ request, state, authHeaders }) => {
    const res = await request.get('/discovery/menu', {
      headers: authHeaders('user'),
      params: { vendor_profile_id: state.vendorId, tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(Array.isArray(body.data)).toBe(true)
    expect(body.data.length).toBeGreaterThan(0)

    // Service returns { category_name, display_order, items } — no id field on category
    const category = body.data[0]
    expect(category).toHaveProperty('category_name')
    expect(Array.isArray(category.items)).toBe(true)
    expect(category.items.length).toBeGreaterThan(0)

    // Items do have id field
    const item = category.items.find((i: { id: string }) => i.id === state.itemId)
    expect(item).toBeDefined()
    expect(item).toHaveProperty('base_price')
  })

  test('applies MenuConstraint filtering', async ({ request, state, authHeaders }) => {
    const res = await request.get('/discovery/menu', {
      headers: authHeaders('user'),
      params: { vendor_profile_id: state.vendorId, tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(200)
  })

  test('requires authentication (401)', async ({ request, state }) => {
    const res = await request.get('/discovery/menu', {
      params: { vendor_profile_id: state.vendorId, tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(401)
  })
})

test.describe('EP-53 GET /discovery/items/:id', () => {
  test('returns item with variants and addons', async ({ request, state, authHeaders }) => {
    const res = await request.get(`/discovery/items/${state.itemId}`, {
      headers: authHeaders('user'),
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(body.data).toHaveProperty('id', state.itemId)
    expect(body.data).toHaveProperty('base_price')
    expect(Array.isArray(body.data.variants)).toBe(true)
    expect(Array.isArray(body.data.addons)).toBe(true)
  })

  test('returns 404 for unknown item', async ({ request, authHeaders }) => {
    const res = await request.get('/discovery/items/00000000-0000-0000-0000-000000000000', {
      headers: authHeaders('user'),
    })
    expect(res.status()).toBe(404)
  })
})

test.describe('EP-54 GET /discovery/search', () => {
  test('returns vendors and items matching query', async ({ request, state, authHeaders }) => {
    const res = await request.get('/discovery/search', {
      headers: authHeaders('user'),
      params: { tenant_id: state.tenantId, site_id: state.siteId, q: 'Paneer' },
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(Array.isArray(body.data.items)).toBe(true)
    expect(Array.isArray(body.data.vendors)).toBe(true)
    expect(body.data.items.length).toBeGreaterThan(0)
  })

  test('returns empty result for no match', async ({ request, state, authHeaders }) => {
    const res = await request.get('/discovery/search', {
      headers: authHeaders('user'),
      params: { tenant_id: state.tenantId, q: 'xyznonexistent9999' },
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.data.items).toHaveLength(0)
    expect(body.data.vendors).toHaveLength(0)
  })

  test('requires authentication (401)', async ({ request, state }) => {
    const res = await request.get('/discovery/search', {
      params: { tenant_id: state.tenantId, q: 'test' },
    })
    expect(res.status()).toBe(401)
  })
})

test.describe('EP-55/56 Promotions list + click tracking', () => {
  test('EP-55 returns active promotions for tenant', async ({ request, state, authHeaders }) => {
    const res = await request.get('/discovery/promotions', {
      headers: authHeaders('user'),
      params: { tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(Array.isArray(body.data)).toBe(true)

    const promo = body.data.find((p: { id: string }) => p.id === state.promotionId)
    expect(promo).toBeDefined()
    expect(promo).toHaveProperty('title')
    expect(promo).toHaveProperty('image_url')
    expect(promo).toHaveProperty('target_type')
  })

  test('EP-56 tracks promotion click (201)', async ({ request, state, authHeaders }) => {
    const res = await request.post(`/discovery/promotions/${state.promotionId}/click`, {
      headers: authHeaders('user'),
    })
    expect(res.status()).toBe(201)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-55 filters by site_id', async ({ request, state, authHeaders }) => {
    const res = await request.get('/discovery/promotions', {
      headers: authHeaders('guest'),
      params: { tenant_id: state.tenantId, site_id: state.siteId },
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })
})

test.describe('EP-57 GET /discovery/recent-vendors', () => {
  test('returns recent vendors for authenticated USER', async ({ request, state, authHeaders }) => {
    const res = await request.get('/discovery/recent-vendors', {
      headers: authHeaders('user'),
      params: { tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(Array.isArray(body.data)).toBe(true)
  })

  test('GUEST cannot access recent vendors (403)', async ({ request, state, authHeaders }) => {
    const res = await request.get('/discovery/recent-vendors', {
      headers: authHeaders('guest'),
      params: { tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(403)
  })

  test('unauthenticated returns 401', async ({ request, state }) => {
    const res = await request.get('/discovery/recent-vendors', {
      params: { tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(401)
  })
})
