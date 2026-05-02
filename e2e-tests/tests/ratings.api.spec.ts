import { test, expect, APIRequestContext } from '@playwright/test';

let apiContext: APIRequestContext;
let token: string;
const randomOrderId = () =>
  `00000000-0000-4000-8000-${Date.now().toString().slice(-12).padStart(12, '0')}`;
const isUuid = (v: string) =>
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(
    v,
  );

test.beforeAll(async ({ playwright }) => {
  apiContext = await playwright.request.newContext({
    baseURL: 'http://127.0.0.1:3000',
  });

  const loginResponse = await apiContext.post('/auth/login/password', {
    data: {
      phone: '+919999900004',
      password: 'Test@1234',
    },
  });
  expect(loginResponse.ok()).toBeTruthy();
  const loginData = await loginResponse.json();
  token = loginData.data.access_token;

});

test.describe('Module 2: Ratings APIs (EP-68/69/70)', () => {
  test('EP-70: GET /orders/ratings/me', async () => {
    const response = await apiContext.get('/orders/ratings/me', {
      headers: { Authorization: `Bearer ${token}` },
    });

    expect(response.ok()).toBeTruthy();
    const result = await response.json();
    const rows = result.data;
    expect(Array.isArray(rows)).toBeTruthy();
  });

  test('EP-68: POST /orders/:order_id/ratings', async () => {
    const listResp = await apiContext.get('/orders/ratings/me', {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect(listResp.ok()).toBeTruthy();
    const listBody = await listResp.json();
    const rows = (listBody.data ?? []) as Array<{ order_id: string }>;

    const candidate = rows.find((r) => isUuid(r.order_id));
    if (candidate) {
      // Contract upsert path: existing order should update and return rating_id.
      const response = await apiContext.post(
        `/orders/${candidate.order_id}/ratings`,
        {
          headers: { Authorization: `Bearer ${token}` },
          data: {
            rating: 4,
            review: 'Playwright: EP-68 upsert test',
          },
        },
      );
      expect(response.ok()).toBeTruthy();
      const body = await response.json();
      expect(body.success).toBeTruthy();
      expect(body.rating_id ?? body.data?.rating_id).toBeDefined();
      return;
    }

    // If no prior ratings exist, endpoint should still respond deterministically.
    const response = await apiContext.post(`/orders/${randomOrderId()}/ratings`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        rating: 4,
        review: 'Playwright: EP-68 validation path',
      },
    });
    expect([400, 404]).toContain(response.status());
  });

  test('EP-69: PUT /orders/:order_id/ratings (existing rating)', async () => {
    const listResp = await apiContext.get('/orders/ratings/me', {
      headers: { Authorization: `Bearer ${token}` },
    });
    expect(listResp.ok()).toBeTruthy();
    const listBody = await listResp.json();
    const rows = (listBody.data ?? []) as Array<{ order_id: string }>;
    test.skip(rows.length === 0, 'No existing ratings available to edit');

    const editable = rows.find((r) => isUuid(r.order_id));
    test.skip(!editable, 'No UUID order_id rating available to edit');
    const orderId = editable!.order_id;
    const response = await apiContext.put(`/orders/${orderId}/ratings`, {
      headers: { Authorization: `Bearer ${token}` },
      data: {
        rating: 5,
        review: 'Playwright: EP-69 edit test',
      },
    });

    expect(response.ok()).toBeTruthy();
    const body = await response.json();
    expect(body.success).toBeTruthy();
  });
});

