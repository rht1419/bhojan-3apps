import { Test, TestingModule } from '@nestjs/testing';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import request from 'supertest';
import { AppModule } from './../src/app.module.js';
import { PrismaClient } from '@prisma/client';
import { TokenService } from './../src/auth/services/jwt.service.js';

describe('VendorOrdersController (e2e)', () => {
  let app: INestApplication;
  let prisma: PrismaClient;
  let tokenService: TokenService;

  let tenantId: string;
  let siteId: string;
  let vendorId: string;
  let userId: string;
  let vendorUserId: string;
  let vendorAccessToken: string;
  let orderId: string;

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
    await app.init();

    prisma = new PrismaClient();
    tokenService = app.get<TokenService>(TokenService);

    // Setup Test Data
    const tenant = await prisma.tenant.create({
      data: { name: 'Test Tenant Vendor', domain: 'testvendor.com' }
    });
    tenantId = tenant.id;

    const site = await prisma.tenantSite.create({
      data: { name: 'HQ Vendor', tenant_id: tenantId }
    });
    siteId = site.id;

    const user = await prisma.user.create({
      data: {
        phone: '+1122334466',
        full_name: 'Order Tester 3',
        role: 'USER',
        tenant_id: tenantId,
      }
    });
    userId = user.id;

    const vendorUser = await prisma.user.create({
      data: { phone: '+5544332222', full_name: 'Vendor 3', role: 'VENDOR', tenant_id: tenantId }
    });
    vendorUserId = vendorUser.id;

    const vendor = await prisma.vendorProfile.create({
      data: {
        user_id: vendorUser.id,
        business_name: 'Vendor Test Resto',
        accepts_orders: true,
        is_open: true
      }
    });
    vendorId = vendor.id;

    vendorAccessToken = tokenService.issueAccessToken({
      sub: vendorUser.id,
      role: vendorUser.role,
      tenant_id: tenantId,
      is_employee: false
    });

    const category = await prisma.menuCategory.create({
      data: { name: 'Snacks', vendor_id: vendorId }
    });

    const item = await prisma.menuItem.create({
      data: {
        vendor_id: vendorId,
        category_id: category.id,
        name: 'Sandwich',
        base_price: 30.0,
      }
    });

    // Directly seed an order to simulate an incoming order for the vendor
    const order = await prisma.order.create({
      data: {
        tenant_id: tenantId,
        site_id: siteId,
        user_id: userId,
        vendor_id: vendorId,
        order_number: `VENDOR-TEST-${Date.now()}`,
        delivery_type: 'TAKEAWAY',
        status: 'PLACED',
        subtotal: 30.0,
        total_amount: 30.0,
        items: {
          create: [
            {
              item_id: item.id,
              name: 'Sandwich',
              quantity: 1,
              unit_price: 30.0,
              subtotal: 30.0
            }
          ]
        }
      }
    });
    orderId = order.id;
  });

  afterAll(async () => {
    await prisma.$disconnect();
    await app.close();
  });

  describe('GET /vendor/orders', () => {
    it('should list orders for the vendor', async () => {
      const response = await request(app.getHttpServer())
        .get('/vendor/orders')
        .set('Authorization', `Bearer ${vendorAccessToken}`)
        .expect(200);

      expect(Array.isArray(response.body.data)).toBe(true);
      expect(response.body.data.length).toBeGreaterThanOrEqual(1);
    });
  });

  describe('PATCH /vendor/orders/:id/status', () => {
    it('should accept an order and update status to ACCEPTED', async () => {
      const response = await request(app.getHttpServer())
        .patch(`/vendor/orders/${orderId}/status`)
        .set('Authorization', `Bearer ${vendorAccessToken}`)
        .send({ status: 'ACCEPTED', eta_mins: 15 })
        .expect(200);

      // The update response shape may nest the order or return it directly
      const body = response.body.id ? response.body : response.body.order ?? response.body;
      expect(body.status).toBe('ACCEPTED');
    });

    it('should update status to PREPARING', async () => {
      const response = await request(app.getHttpServer())
        .patch(`/vendor/orders/${orderId}/status`)
        .set('Authorization', `Bearer ${vendorAccessToken}`)
        .send({ status: 'PREPARING' })
        .expect(200);

      expect(response.body.status).toBe('PREPARING');
    });
  });

  describe('GET /vendor/orders/capacity-check', () => {
    it('should check vendor capacity', async () => {
      const response = await request(app.getHttpServer())
        .get('/vendor/orders/capacity-check')
        .set('Authorization', `Bearer ${vendorAccessToken}`)
        .expect(200);

      // Actual response: { accepts_orders, concurrent_max, current_active_orders, utilization_pct }
      expect(response.body).toHaveProperty('accepts_orders');
      expect(response.body).toHaveProperty('concurrent_max');
      expect(response.body).toHaveProperty('current_active_orders');
      expect(response.body).toHaveProperty('utilization_pct');
    });
  });
});
