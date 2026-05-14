import { Test, TestingModule } from '@nestjs/testing';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import request from 'supertest';
import { AppModule } from './../src/app.module.js';
import { PrismaClient } from '@prisma/client';
import { TokenService } from './../src/auth/services/jwt.service.js';

describe('OrdersController (e2e)', () => {
  let app: INestApplication;
  let prisma: PrismaClient;
  let tokenService: TokenService;

  let tenantId: string;
  let siteId: string;
  let vendorId: string;
  let userId: string;
  let userAccessToken: string;
  let menuItemId: string;
  let orderId: string;
  let cartSessionId: string;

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
      data: { name: 'Test Tenant Orders', domain: 'testorders.com' }
    });
    tenantId = tenant.id;

    const site = await prisma.tenantSite.create({
      data: { name: 'HQ Orders', tenant_id: tenantId }
    });
    siteId = site.id;

    const user = await prisma.user.create({
      data: {
        phone: '+1122334455',
        full_name: 'Order Tester',
        role: 'USER',
        tenant_id: tenantId,
        wallet: { create: { balance: 5000, tenant_id: tenantId } }
      }
    });
    userId = user.id;

    userAccessToken = tokenService.issueAccessToken({
      sub: user.id,
      role: user.role,
      tenant_id: tenantId,
      is_employee: false
    });

    const vendorUser = await prisma.user.create({
      data: { phone: '+5544332211', full_name: 'Vendor Orders', role: 'VENDOR', tenant_id: tenantId }
    });

    const vendor = await prisma.vendorProfile.create({
      data: {
        user_id: vendorUser.id,
        business_name: 'Order Test Resto',
        accepts_orders: true,
        is_open: true
      }
    });
    vendorId = vendor.id;

    const category = await prisma.menuCategory.create({
      data: { name: 'Drinks', vendor_id: vendorId }
    });

    const item = await prisma.menuItem.create({
      data: {
        vendor_id: vendorId,
        category_id: category.id,
        name: 'Coffee',
        base_price: 50.0,
      }
    });
    menuItemId = item.id;
  });

  afterAll(async () => {
    await prisma.$disconnect();
    await app.close();
  });

  describe('Step 1 — Add item to cart', () => {
    it('should add an item and return a cart_id', async () => {
      const res = await request(app.getHttpServer())
        .post('/cart/items')
        .set('Authorization', `Bearer ${userAccessToken}`)
        .send({
          vendor_id: vendorId,
          tenant_id: tenantId,
          menu_item_id: menuItemId,
          quantity: 2
        });

      if (res.status !== 201) console.log('Cart error:', res.body);
      expect(res.status).toBe(201);
      expect(res.body).toHaveProperty('cart_id');
      cartSessionId = res.body.cart_id;
    });
  });

  describe('Step 2 — Place order from cart', () => {
    it('should place an order using cart_session_id', async () => {
      const res = await request(app.getHttpServer())
        .post('/orders')
        .set('Authorization', `Bearer ${userAccessToken}`)
        .send({
          cart_session_id: cartSessionId,
          payment_method: 'WALLET',
          delivery_type: 'TAKEAWAY',
        });

      if (res.status !== 201) console.log('Order error:', res.body);
      expect(res.status).toBe(201);
      expect(res.body).toHaveProperty('id');
      expect(res.body.status).toBe('PLACED');
      orderId = res.body.id;
    });
  });

  describe('Step 3 — Retrieve order', () => {
    it('should retrieve the placed order by ID', async () => {
      const res = await request(app.getHttpServer())
        .get(`/orders/${orderId}`)
        .set('Authorization', `Bearer ${userAccessToken}`);

      if (res.status !== 200) console.log('Get order error:', res.body);
      expect(res.status).toBe(200);
      expect(res.body.id).toBe(orderId);
    });
  });

  describe('Step 4 — Cancel order', () => {
    it('should cancel the order', async () => {
      const res = await request(app.getHttpServer())
        .patch(`/orders/${orderId}/cancel`)
        .set('Authorization', `Bearer ${userAccessToken}`)
        .send({ reason: 'Changed my mind' });

      if (res.status !== 200) console.log('Cancel error:', res.body);
      expect(res.status).toBe(200);
      expect(res.body.status).toBe('CANCELLED');
    });
  });
});
