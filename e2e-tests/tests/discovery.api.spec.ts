import { test, expect, APIRequestContext } from '@playwright/test';

let apiContext: APIRequestContext;
let token: string;
let tenantId: string;
let vendorId: string;

test.beforeAll(async ({ playwright }) => {
  apiContext = await playwright.request.newContext({
    baseURL: 'http://localhost:3000',
  });

  const loginResponse = await apiContext.post('/auth/login/password', {
    data: {
      phone: '+919999900004',
      password: 'Test@1234',
    },
  });
  
  if (!loginResponse.ok()) {
    console.error('Login failed:', await loginResponse.text());
  }
  expect(loginResponse.ok()).toBeTruthy();
  
  const loginData = await loginResponse.json();
  token = loginData.data.access_token;
  expect(token).toBeDefined();

  // Get Default Tenant
  const tenantResponse = await apiContext.get('/discovery/default-tenant', {
    headers: {
      'Authorization': `Bearer ${token}`,
    },
  });
  expect(tenantResponse.ok()).toBeTruthy();
  const tenantData = await tenantResponse.json();
  tenantId = tenantData.data.id;
  expect(tenantId).toBeDefined();
});

test.describe('Module 2: Discovery APIs', () => {
  
  test('EP-50: Get Vendors list', async () => {
    const response = await apiContext.get('/discovery/vendors', {
      params: {
        tenant_id: tenantId,
      },
      headers: {
        'Authorization': `Bearer ${token}`,
      },
    });
    expect(response.ok()).toBeTruthy();
    const result = await response.json();
    const data = result.data;
    expect(Array.isArray(data.items)).toBeTruthy();
    if (data.items.length > 0) {
      vendorId = data.items[0].id;
      expect(data.items[0].business_name).toBeDefined();
    }
  });

  test('EP-51: Get Menu for a vendor', async () => {
    test.skip(!vendorId, 'No vendor found in previous test');
    const response = await apiContext.get('/discovery/menu', {
      params: {
        vendor_profile_id: vendorId,
        tenant_id: tenantId,
      },
      headers: {
        'Authorization': `Bearer ${token}`,
      },
    });
    expect(response.ok()).toBeTruthy();
    const result = await response.json();
    const data = result.data;
    expect(data.categories).toBeDefined();
  });

  test('EP-55: Get Promotions', async () => {
    const response = await apiContext.get('/discovery/promotions', {
      params: {
        tenant_id: tenantId,
      },
      headers: {
        'Authorization': `Bearer ${token}`,
      },
    });
    expect(response.ok()).toBeTruthy();
    const data = await response.json();
    expect(Array.isArray(data)).toBeTruthy();
  });

  test('EP-52: Search for items', async () => {
    const response = await apiContext.get('/discovery/search', {
      params: {
        tenant_id: tenantId,
        q: 'biryani',
      },
      headers: {
        'Authorization': `Bearer ${token}`,
      },
    });
    expect(response.ok()).toBeTruthy();
    const data = await response.json();
    expect(data.items).toBeDefined();
  });
});
