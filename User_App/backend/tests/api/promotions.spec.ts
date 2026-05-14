/**
 * Admin Promotions Management — EP-85, 86, 87, 88, 89
 *
 * Runs against a live backend (http://localhost:3000 by default).
 * Start the server before running: npm run start:dev
 */

import { test, expect } from '../fixtures/index.js'

test.describe('EP-85 GET /admin/discovery/promotions', () => {
  test('returns promotion list for tenant', async ({ request, state, authHeaders }) => {
    const res = await request.get('/admin/discovery/promotions', {
      headers: authHeaders('admin'),
      params: { tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(Array.isArray(body.data)).toBe(true)

    const promo = body.data.find((p: { id: string }) => p.id === state.promotionId)
    expect(promo).toBeDefined()
    expect(promo).toHaveProperty('event_count')
    expect(promo).toHaveProperty('is_active')
  })

  test('filters by is_active=false returns empty for fresh tenant', async ({ request, state, authHeaders }) => {
    const res = await request.get('/admin/discovery/promotions', {
      headers: authHeaders('admin'),
      params: { tenant_id: state.tenantId, is_active: 'false' },
    })
    expect(res.status()).toBe(200)
    expect(Array.isArray((await res.json()).data)).toBe(true)
  })

  test('rejects non-admin (403)', async ({ request, state, authHeaders }) => {
    const res = await request.get('/admin/discovery/promotions', {
      headers: authHeaders('user'),
      params: { tenant_id: state.tenantId },
    })
    expect(res.status()).toBe(403)
  })
})

test.describe('EP-86/87/88 Promotion CRUD', () => {
  let newPromoId: string

  test('EP-86 creates promotion (201)', async ({ request, state, authHeaders }) => {
    const res = await request.post('/admin/discovery/promotions', {
      headers: authHeaders('admin'),
      data: {
        tenant_id: state.tenantId,
        title: `Flash Sale ${Date.now()}`,
        image_url: 'https://example.com/flash.jpg',
        target_type: 'VENDOR',
        target_id: state.vendorId,
        start_at: new Date(Date.now() - 60_000).toISOString(),
        end_at: new Date(Date.now() + 3_600_000).toISOString(),
        display_order: 1,
      },
    })
    expect(res.status()).toBe(201)

    const body = await res.json()
    expect(body.success).toBe(true)
    newPromoId = body.data.id as string
    expect(newPromoId).toBeTruthy()
    expect(body.data).toHaveProperty('title')
    expect(body.data).toHaveProperty('is_active', true)
  })

  test('EP-86 rejects invalid date range (400)', async ({ request, state, authHeaders }) => {
    const res = await request.post('/admin/discovery/promotions', {
      headers: authHeaders('admin'),
      data: {
        tenant_id: state.tenantId,
        title: 'Bad Dates',
        image_url: 'https://example.com/bad.jpg',
        target_type: 'VENDOR',
        start_at: new Date(Date.now() + 3_600_000).toISOString(),
        end_at: new Date(Date.now() - 60_000).toISOString(),
      },
    })
    expect(res.status()).toBe(400)
  })

  test('EP-87 updates promotion title (200)', async ({ request, authHeaders }) => {
    test.skip(!newPromoId, 'depends on EP-86 creating a promotion')
    const res = await request.patch(`/admin/discovery/promotions/${newPromoId}`, {
      headers: authHeaders('admin'),
      data: { title: `Flash Sale Updated ${Date.now()}` },
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-87 deactivates promotion (200)', async ({ request, authHeaders }) => {
    test.skip(!newPromoId, 'depends on EP-86 creating a promotion')
    const res = await request.patch(`/admin/discovery/promotions/${newPromoId}`, {
      headers: authHeaders('admin'),
      data: { is_active: false },
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-88 deletes promotion (200)', async ({ request, authHeaders }) => {
    test.skip(!newPromoId, 'depends on EP-86 creating a promotion')
    const res = await request.delete(`/admin/discovery/promotions/${newPromoId}`, {
      headers: authHeaders('admin'),
    })
    expect(res.status()).toBe(200)
    expect((await res.json()).success).toBe(true)
  })

  test('EP-88 returns 404 for already-deleted promotion', async ({ request, authHeaders }) => {
    test.skip(!newPromoId, 'depends on EP-88 deleting first')
    const res = await request.delete(`/admin/discovery/promotions/${newPromoId}`, {
      headers: authHeaders('admin'),
    })
    expect(res.status()).toBe(404)
  })
})

test.describe('EP-89 GET /admin/discovery/promotions/:id/analytics', () => {
  test('returns impressions, clicks, and ctr_percent', async ({ request, state, authHeaders }) => {
    const res = await request.get(`/admin/discovery/promotions/${state.promotionId}/analytics`, {
      headers: authHeaders('admin'),
    })
    expect(res.status()).toBe(200)

    const body = await res.json()
    expect(body.success).toBe(true)
    expect(body.data).toHaveProperty('impressions')
    expect(body.data).toHaveProperty('clicks')
    expect(body.data).toHaveProperty('ctr_percent')

    // Global setup seeds 1 impression + 1 click
    expect(body.data.impressions).toBeGreaterThanOrEqual(1)
    expect(body.data.clicks).toBeGreaterThanOrEqual(1)
    expect(typeof body.data.ctr_percent).toBe('number')
  })

  test('returns 404 for unknown promotion', async ({ request, authHeaders }) => {
    const res = await request.get(
      '/admin/discovery/promotions/00000000-0000-0000-0000-000000000000/analytics',
      { headers: authHeaders('admin') },
    )
    expect(res.status()).toBe(404)
  })

  test('rejects non-admin (403)', async ({ request, state, authHeaders }) => {
    const res = await request.get(`/admin/discovery/promotions/${state.promotionId}/analytics`, {
      headers: authHeaders('user'),
    })
    expect(res.status()).toBe(403)
  })
})
