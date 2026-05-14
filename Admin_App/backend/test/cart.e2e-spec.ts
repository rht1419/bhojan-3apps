import { Test, TestingModule } from '@nestjs/testing';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import request from 'supertest';
import { AppModule } from './../src/app.module.js';
import { PrismaClient } from '@prisma/client';
import { TokenService } from './../src/auth/services/jwt.service.js';

describe('CartController (e2e)', () => {
  let app: INestApplication;
  let prisma: PrismaClient;
  let tokenService: TokenService;

  let tenantId: string;
  let vendorId: string;
  let userId: string;
  let menuItemId: string;
  let userAccessToken: string;

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
    await app.init();

    prisma = new PrismaClient();
    tokenService = app.get<TokenService>(TokenService);

    // 1. Seed Database for Cart tests
    const tenant = await prisma.tenant.create({
      data: { name: 'Test Tenant', domain: 'test.com' }
    });
    tenantId = tenant.id;

    // Create a User
    const user = await prisma.user.create({
      data: {
        phone: '+1234567890',
        full_name: 'Test User',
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

    // Create a Vendor
    const vendorUser = await prisma.user.create({
      data: {
        phone: '+0987654321',
        full_name: 'Test Vendor',
        role: 'VENDOR',
        tenant_id: tenantId
      }
    });

    const vendor = await prisma.vendorProfile.create({
      data: {
        user_id: vendorUser.id,
        business_name: 'Test Restaurant',
        accepts_orders: true,
        is_open: true
      }
    });
    vendorId = vendor.id;

    // Create a Menu Category and Item
    const category = await prisma.menuCategory.create({
      data: { name: 'Mains', vendor_id: vendorId }
    });

    const item = await prisma.menuItem.create({
      data: {
        vendor_id: vendorId,
        category_id: category.id,
        name: 'Test Burger',
        base_price: 100.0,
      }
    });
    menuItemId = item.id;
  });

  afterAll(async () => {
    await prisma.$disconnect();
    await app.close();
  });

  describe('POST /cart/items', () => {
    it('should add an item to the cart successfully', async () => {
      const response = await request(app.getHttpServer())
        .post('/cart/items')
        .set('Authorization', `Bearer ${userAccessToken}`)
        .send({
          vendor_id: vendorId,
          tenant_id: tenantId,
          menu_item_id: menuItemId,
          quantity: 2
        });

      if (response.status !== 201) console.log('Add cart error:', response.body);
      expect(response.status).toBe(201);
      // Response has cart_id, cart_item_id, quantity, subtotal, unit_price
      expect(response.body).toHaveProperty('cart_id');
      expect(response.body).toHaveProperty('cart_item_id');
      expect(response.body.quantity).toBe(2);
      expect(response.body.unit_price).toBe(100);
      expect(response.body.subtotal).toBe(200);
    });
  });

  describe('GET /cart', () => {
    it('should retrieve the user cart', async () => {
      const response = await request(app.getHttpServer())
        .get(`/cart?vendor_id=${vendorId}&tenant_id=${tenantId}`)
        .set('Authorization', `Bearer ${userAccessToken}`);

      if (response.status !== 200) console.log('Get cart error:', response.body);
      expect(response.status).toBe(200);
      expect(response.body).toHaveProperty('items');
      expect(response.body.items.length).toBeGreaterThan(0);
      expect(response.body.items[0].quantity).toBe(2);
    });
  });
});
