import { randomUUID } from 'crypto';
import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import { FoodType, PromotionEventType, PromotionTargetType, Role, SubsidyType } from '@prisma/client';
import { AppModule } from '../app.module.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { globalValidationPipe } from '../common/pipes/validation.pipe.js';
import { ResponseInterceptor } from '../common/interceptors/response.interceptor.js';
import { HttpExceptionFilter } from '../common/filters/http-exception.filter.js';

describe('Discovery & Admin endpoint verification (Module 2)', () => {
  jest.setTimeout(180000);

  let app: INestApplication;
  let prisma: PrismaService;
  let jwt: JwtService;
  let config: ConfigService;

  let tenantId = '';
  let siteId = '';
  let secondSiteId = '';
  let adminId = '';
  let guestId = '';
  let userId = '';
  let vendorUserId = '';
  let vendorId = '';
  let categoryId = '';
  let itemId = '';
  let promotionId = '';
  let mappingId = '';

  let adminToken = '';
  let guestToken = '';
  let userToken = '';

  const uid = `disc-${Date.now()}`;
  const phones: string[] = [];

  const makePhone = (seed: number) => {
    const raw = `${Date.now()}${seed}`.slice(-10);
    const phone = `+91${raw}`;
    phones.push(phone);
    return phone;
  };

  const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    app.useGlobalPipes(globalValidationPipe);
    app.useGlobalFilters(new HttpExceptionFilter());
    app.useGlobalInterceptors(new ResponseInterceptor());
    await app.init();

    prisma = moduleFixture.get(PrismaService);
    jwt = moduleFixture.get(JwtService);
    config = moduleFixture.get(ConfigService);

    const tenant = await prisma.tenant.create({
      data: {
        name: `Tenant ${uid}`,
        domain: `${uid}.example.com`,
        is_active: true,
      },
    });
    tenantId = tenant.id;

    await prisma.tenantSettings.create({
      data: {
        tenant_id: tenantId,
        subsidy_per_meal: 50,
        subsidy_type: SubsidyType.FLAT,
        meal_window_start: '09:00',
        meal_window_end: '18:00',
        is_discovery_enabled: true,
      },
    });

    const site = await prisma.tenantSite.create({
      data: {
        tenant_id: tenantId,
        name: `B6 ${uid}`,
        city: 'Mumbai',
        building: 'B6',
        floor: '1st Floor',
        is_active: true,
      },
    });
    siteId = site.id;

    const site2 = await prisma.tenantSite.create({
      data: {
        tenant_id: tenantId,
        name: `B2 ${uid}`,
        city: 'Mumbai',
        building: 'B2',
        floor: 'Ground',
        is_active: true,
      },
    });
    secondSiteId = site2.id;

    const admin = await prisma.user.create({
      data: {
        phone: makePhone(1),
        full_name: 'Ops Admin',
        role: Role.OPS_ADMIN,
        tenant_id: tenantId,
        is_active: true,
        is_verified: true,
      },
    });
    adminId = admin.id;

    const guest = await prisma.user.create({
      data: {
        phone: makePhone(2),
        full_name: 'Guest User',
        role: Role.GUEST,
        tenant_id: tenantId,
        is_active: true,
        is_verified: true,
      },
    });
    guestId = guest.id;

    const user = await prisma.user.create({
      data: {
        phone: makePhone(3),
        full_name: 'Employee User',
        role: Role.USER,
        tenant_id: tenantId,
        is_employee: true,
        is_active: true,
        is_verified: true,
      },
    });
    userId = user.id;

    const vendorUser = await prisma.user.create({
      data: {
        phone: makePhone(4),
        full_name: 'Vendor Owner',
        role: Role.VENDOR,
        tenant_id: tenantId,
        is_active: true,
        is_verified: true,
      },
    });
    vendorUserId = vendorUser.id;

    const vp = await prisma.vendorProfile.create({
      data: {
        user_id: vendorUserId,
        business_name: `Vendor ${uid}`,
        cuisine: 'North Indian',
        is_open: true,
        accepts_orders: true,
      },
    });
    vendorId = vp.id;

    const category = await prisma.menuCategory.create({
      data: {
        vendor_id: vendorId,
        name: `Main ${uid}`,
        is_active: true,
      },
    });
    categoryId = category.id;

    const item = await prisma.menuItem.create({
      data: {
        vendor_id: vendorId,
        category_id: categoryId,
        name: `Paneer Bowl ${uid}`,
        base_price: 120,
        food_type: FoodType.VEG,
        is_active: true,
        is_available: true,
        attributes: { calories_kcal: 320, protein_g: 18, is_healthy: true },
      },
    });
    itemId = item.id;

    await prisma.itemVariant.create({
      data: {
        item_id: itemId,
        name: 'Half',
        price_delta: 0,
      },
    });
    await prisma.itemAddon.create({
      data: {
        item_id: itemId,
        name: 'Extra Cheese',
        price: 20,
      },
    });

    const mapping = await prisma.tenantVendorMapping.create({
      data: {
        tenant_id: tenantId,
        site_id: siteId,
        vendor_id: vendorId,
        is_visible: true,
        is_featured: true,
        created_by_admin: adminId,
      },
    });
    mappingId = mapping.id;

    const promo = await prisma.promotion.create({
      data: {
        tenant_id: tenantId,
        site_id: siteId,
        title: `Lunch Offer ${uid}`,
        image_url: 'https://example.com/banner.jpg',
        target_type: PromotionTargetType.VENDOR,
        target_id: vendorId,
        start_at: new Date(Date.now() - 60_000),
        end_at: new Date(Date.now() + 60 * 60 * 1000),
        created_by: adminId,
      },
    });
    promotionId = promo.id;

    await prisma.vendorRating.create({
      data: {
        vendor_id: vendorId,
        user_id: userId,
        order_id: `${uid}-order-1`,
        rating: 5,
      },
    });

    await prisma.promotionEvent.createMany({
      data: [
        { promotion_id: promotionId, user_id: userId, event_type: PromotionEventType.IMPRESSION },
        { promotion_id: promotionId, user_id: userId, event_type: PromotionEventType.CLICK },
      ],
    });

    const secret = config.getOrThrow<string>('JWT_SECRET');
    adminToken = jwt.sign({ sub: adminId, role: Role.OPS_ADMIN, tenant_id: tenantId, is_employee: false }, { secret, expiresIn: '1h' });
    guestToken = jwt.sign({ sub: guestId, role: Role.GUEST, tenant_id: tenantId, is_employee: false }, { secret, expiresIn: '1h' });
    userToken = jwt.sign({ sub: userId, role: Role.USER, tenant_id: tenantId, is_employee: true }, { secret, expiresIn: '1h' });
  });

  afterAll(async () => {
    // NOTE: We intentionally avoid cleanup deletes because this DB enforces
    // immutable audit protections via DB triggers that block some cascades.
    // Test fixtures use unique IDs/timestamps to avoid conflicts across runs.
    if (app) await app.close();
  });

  it('EP-96: GET /tenants/:tenantId/sites', async () => {
    const res = await request(app.getHttpServer()).get(`/tenants/${tenantId}/sites`);
    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(Array.isArray(res.body.data.data)).toBe(true);
  });

  it('EP-99/100/101: admin site CRUD', async () => {
    const create = await request(app.getHttpServer())
      .post(`/admin/tenants/${tenantId}/sites`)
      .set(auth(adminToken))
      .send({ name: `B9 ${uid}`, city: 'Mumbai', display_order: 7 });
    expect(create.status).toBe(201);
    const createdId = (create.body.data.id ?? create.body.data?.data?.id) as string;

    const patch = await request(app.getHttpServer())
      .patch(`/admin/tenants/${tenantId}/sites/${createdId}`)
      .set(auth(adminToken))
      .send({ floor: '2nd Floor' });
    expect(patch.status).toBe(200);

    const remove = await request(app.getHttpServer())
      .delete(`/admin/tenants/${tenantId}/sites/${createdId}`)
      .set(auth(adminToken));
    expect(remove.status).toBe(200);
  });

  it('EP-98/95: set default location + default tenant', async () => {
    const setLocation = await request(app.getHttpServer())
      .patch('/auth/profile/default-location')
      .set(auth(guestToken))
      .send({
        tenant_id: tenantId,
        site_id: siteId,
        vendor_profile_id: vendorId,
      });
    expect(setLocation.status).toBe(200);
    expect(setLocation.body.success).toBe(true);

    const setTenant = await request(app.getHttpServer())
      .patch('/auth/profile/default-tenant')
      .set(auth(guestToken))
      .send({ tenant_id: tenantId });
    expect(setTenant.status).toBe(200);
    expect(setTenant.body.success).toBe(true);
  });

  it('EP-95/98: employee may set defaults within own tenant', async () => {
    const okLocation = await request(app.getHttpServer())
      .patch('/auth/profile/default-location')
      .set(auth(userToken))
      .send({
        tenant_id: tenantId,
        site_id: siteId,
        vendor_profile_id: vendorId,
      });
    expect(okLocation.status).toBe(200);
    expect(okLocation.body.success).toBe(true);

    const okTenant = await request(app.getHttpServer())
      .patch('/auth/profile/default-tenant')
      .set(auth(userToken))
      .send({ tenant_id: tenantId });
    expect(okTenant.status).toBe(200);
    expect(okTenant.body.success).toBe(true);
  });

  it('EP-95/98: employee cannot use another tenant (EMPLOYEE_TENANT_LOCKED)', async () => {
    const wrongTenantId = randomUUID();

    const loc = await request(app.getHttpServer())
      .patch('/auth/profile/default-location')
      .set(auth(userToken))
      .send({
        tenant_id: wrongTenantId,
        site_id: siteId,
        vendor_profile_id: vendorId,
      });
    expect(loc.status).toBe(403);
    expect(loc.body.success).toBe(false);
    expect(loc.body.error.code).toBe('EMPLOYEE_TENANT_LOCKED');

    const tenantRes = await request(app.getHttpServer())
      .patch('/auth/profile/default-tenant')
      .set(auth(userToken))
      .send({ tenant_id: wrongTenantId });
    expect(tenantRes.status).toBe(403);
    expect(tenantRes.body.success).toBe(false);
    expect(tenantRes.body.error.code).toBe('EMPLOYEE_TENANT_LOCKED');
  });

  it('EP-50: GET /discovery/vendors', async () => {
    const res = await request(app.getHttpServer())
      .get('/discovery/vendors')
      .set(auth(guestToken))
      .query({ tenant_id: tenantId, site_id: siteId });
    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(Array.isArray(res.body.data.data)).toBe(true);
  });

  it('EP-97: GET /tenants/:tenantId/sites/:siteId/vendors', async () => {
    const res = await request(app.getHttpServer())
      .get(`/tenants/${tenantId}/sites/${siteId}/vendors`)
      .set(auth(userToken));
    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(Array.isArray(res.body.data.data.vendors)).toBe(true);
  });

  it('EP-97: site vendors with is_open=true parses as boolean', async () => {
    const res = await request(app.getHttpServer())
      .get(`/tenants/${tenantId}/sites/${siteId}/vendors`)
      .set(auth(userToken))
      .query({ is_open: 'true' });
    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(Array.isArray(res.body.data.data.vendors)).toBe(true);
  });

  it('EP-51/53: discovery menu + item detail', async () => {
    const menu = await request(app.getHttpServer())
      .get('/discovery/menu')
      .set(auth(userToken))
      .query({ vendor_profile_id: vendorId, tenant_id: tenantId });
    expect(menu.status).toBe(200);
    expect(menu.body.success).toBe(true);

    const item = await request(app.getHttpServer())
      .get(`/discovery/items/${itemId}`)
      .set(auth(userToken));
    expect(item.status).toBe(200);
    expect(item.body.success).toBe(true);
  });

  it('EP-52: discovery search', async () => {
    const res = await request(app.getHttpServer())
      .get('/discovery/search')
      .set(auth(userToken))
      .query({ tenant_id: tenantId, site_id: siteId, q: 'Paneer' });
    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(Array.isArray(res.body.data.items)).toBe(true);
  });

  it('EP-54: recent vendors (USER only)', async () => {
    const ok = await request(app.getHttpServer())
      .get('/discovery/recent-vendors')
      .set(auth(userToken))
      .query({ tenant_id: tenantId });
    expect(ok.status).toBe(200);
    expect(ok.body.success).toBe(true);

    const forbidden = await request(app.getHttpServer())
      .get('/discovery/recent-vendors')
      .set(auth(guestToken))
      .query({ tenant_id: tenantId });
    expect(forbidden.status).toBe(403);
  });

  it('EP-55/56: promotions list + click', async () => {
    const list = await request(app.getHttpServer())
      .get('/discovery/promotions')
      .set(auth(userToken))
      .query({ tenant_id: tenantId });
    expect(list.status).toBe(200);
    expect(list.body.success).toBe(true);
    expect(Array.isArray(list.body.data)).toBe(true);

    const click = await request(app.getHttpServer())
      .post(`/discovery/promotions/${promotionId}/click`)
      .set(auth(userToken));
    expect(click.status).toBe(201);
    expect(click.body.success).toBe(true);
  });

  it('EP-57/95 read path: GET /discovery/default-tenant and tenant settings shape', async () => {
    const defaultTenant = await request(app.getHttpServer())
      .get('/discovery/default-tenant')
      .set(auth(guestToken));
    expect(defaultTenant.status).toBe(200);
    expect(defaultTenant.body.success).toBe(true);

    const settings = await request(app.getHttpServer()).get(`/tenants/${tenantId}/settings`);
    expect(settings.status).toBe(200);
    expect(settings.body.success).toBe(true);
    expect(settings.body.data).toHaveProperty('is_discovery_enabled');
    expect(settings.body.data).toHaveProperty('subsidy_type');
  });

  it('EP-72/73: list assigned + unassigned vendors', async () => {
    const assigned = await request(app.getHttpServer())
      .get(`/admin/tenants/${tenantId}/vendors`)
      .set(auth(adminToken));
    expect(assigned.status).toBe(200);
    expect(assigned.body.success).toBe(true);

    const unassigned = await request(app.getHttpServer())
      .get(`/admin/tenants/${tenantId}/vendors/unassigned`)
      .set(auth(adminToken));
    expect(unassigned.status).toBe(200);
    expect(unassigned.body.success).toBe(true);
  });

  it('EP-74/75/76/83: mapping create-update-delete + visibility patch', async () => {
    const created = await request(app.getHttpServer())
      .post('/admin/tenant-vendor-mapping')
      .set(auth(adminToken))
      .send({
        tenant_id: tenantId,
        site_id: secondSiteId,
        vendor_profile_id: vendorId,
        is_visible: true,
      });
    expect(created.status).toBe(201);
    const mapId = created.body.data.id as string;

    const hide = await request(app.getHttpServer())
      .patch(`/admin/tenant-vendor-mapping/${mapId}`)
      .set(auth(adminToken))
      .send({ is_visible: false, display_order: 3 });
    expect(hide.status).toBe(200);

    const remove = await request(app.getHttpServer())
      .delete(`/admin/tenant-vendor-mapping/${mapId}`)
      .set(auth(adminToken));
    expect(remove.status).toBe(200);
  });

  it('EP-84: platform visibility extension via vendor active state', async () => {
    const suspend = await request(app.getHttpServer())
      .patch(`/admin/vendors/${vendorUserId}`)
      .set(auth(adminToken))
      .send({ is_active: false });
    expect(suspend.status).toBe(200);

    const unsuspend = await request(app.getHttpServer())
      .patch(`/admin/vendors/${vendorUserId}`)
      .set(auth(adminToken))
      .send({ is_active: true });
    expect(unsuspend.status).toBe(200);
  });

  it('EP-85/86/87/88/89: admin promotions CRUD + analytics', async () => {
    const list = await request(app.getHttpServer())
      .get('/admin/discovery/promotions')
      .set(auth(adminToken))
      .query({ tenant_id: tenantId });
    expect(list.status).toBe(200);
    expect(list.body.success).toBe(true);

    const create = await request(app.getHttpServer())
      .post('/admin/discovery/promotions')
      .set(auth(adminToken))
      .send({
        tenant_id: tenantId,
        title: `Flash ${uid}`,
        image_url: 'https://example.com/new.jpg',
        target_type: PromotionTargetType.VENDOR,
        target_id: vendorId,
        start_at: new Date(Date.now() - 60_000).toISOString(),
        end_at: new Date(Date.now() + 3600_000).toISOString(),
      });
    expect(create.status).toBe(201);
    const newPromotionId = create.body.data.id as string;

    const patch = await request(app.getHttpServer())
      .patch(`/admin/discovery/promotions/${newPromotionId}`)
      .set(auth(adminToken))
      .send({ title: `Flash Updated ${uid}` });
    expect(patch.status).toBe(200);

    const analytics = await request(app.getHttpServer())
      .get(`/admin/discovery/promotions/${promotionId}/analytics`)
      .set(auth(adminToken));
    expect(analytics.status).toBe(200);
    expect(analytics.body.success).toBe(true);
    expect(analytics.body.data).toHaveProperty('ctr_percent');

    const del = await request(app.getHttpServer())
      .delete(`/admin/discovery/promotions/${newPromotionId}`)
      .set(auth(adminToken));
    expect(del.status).toBe(200);
  });

  it('EP-58/59/60: favourites CRUD with contract fields', async () => {
    const add = await request(app.getHttpServer())
      .post('/discovery/favourites/vendors')
      .set(auth(userToken))
      .send({ vendor_profile_id: vendorId });
    expect(add.status).toBe(201);
    expect(add.body.success).toBe(true);

    const list = await request(app.getHttpServer())
      .get('/discovery/favourites/vendors')
      .set(auth(userToken));
    expect(list.status).toBe(200);
    expect(list.body.success).toBe(true);
    expect(Array.isArray(list.body.data)).toBe(true);
    expect(list.body.data[0]).toHaveProperty('vendor_profile_id');

    const remove = await request(app.getHttpServer())
      .delete(`/discovery/favourites/vendors/${vendorId}`)
      .set(auth(userToken));
    expect(remove.status).toBe(200);
    expect(remove.body.success).toBe(true);
  });

  it('EP-68/69/70/71/104: ratings endpoints with contract payloads', async () => {
    // order_id must be a UUID — RatingsController uses ParseUUIDPipe on :order_id
    const orderId = randomUUID();
    const submit = await request(app.getHttpServer())
      .post(`/orders/${orderId}/ratings`)
      .set(auth(userToken))
      .send({ vendor_profile_id: vendorId, rating: 4, review: 'Good meal' });
    expect(submit.status).toBe(201);
    expect(submit.body.success).toBe(true);
    expect(submit.body).toHaveProperty('rating_id');

    const edit = await request(app.getHttpServer())
      .put(`/orders/${orderId}/ratings`)
      .set(auth(userToken))
      .send({ vendor_profile_id: vendorId, rating: 5, review: 'Great meal' });
    expect(edit.status).toBe(200);
    expect(edit.body.success).toBe(true);

    const mine = await request(app.getHttpServer())
      .get('/orders/ratings/me')
      .set(auth(userToken));
    expect(mine.status).toBe(200);
    expect(mine.body.success).toBe(true);
    expect(Array.isArray(mine.body.data)).toBe(true);

    const summary = await request(app.getHttpServer())
      .get('/vendor/discovery/ratings/summary')
      .set(
        auth(
          jwt.sign(
            { sub: vendorUserId, role: Role.VENDOR, tenant_id: tenantId, is_employee: false },
            { secret: config.getOrThrow<string>('JWT_SECRET'), expiresIn: '1h' },
          ),
        ),
      );
    expect(summary.status).toBe(200);
    expect(summary.body.success).toBe(true);
    expect(summary.body.data).toHaveProperty('avg_rating');

    const reviews = await request(app.getHttpServer())
      .get('/vendor/discovery/ratings/reviews')
      .set(
        auth(
          jwt.sign(
            { sub: vendorUserId, role: Role.VENDOR, tenant_id: tenantId, is_employee: false },
            { secret: config.getOrThrow<string>('JWT_SECRET'), expiresIn: '1h' },
          ),
        ),
      )
      .query({ page: 1 });
    expect(reviews.status).toBe(200);
    expect(reviews.body.success).toBe(true);
  });

  it('EP-90/91/92: admin rating moderation flow', async () => {
    const rating = await prisma.vendorRating.create({
      data: {
        vendor_id: vendorId,
        user_id: userId,
        order_id: `${uid}-order-3`,
        rating: 1,
        review: 'Bad food',
      },
    });

    await prisma.ratingFlag.create({
      data: {
        rating_id: rating.id,
        flagged_by: userId,
        reason: 'Abusive language',
      },
    });

    const flags = await request(app.getHttpServer())
      .get('/admin/discovery/ratings/flags')
      .set(auth(adminToken));
    expect(flags.status).toBe(200);
    expect(flags.body.success).toBe(true);
    expect(Array.isArray(flags.body.data)).toBe(true);

    const moderate = await request(app.getHttpServer())
      .patch(`/admin/discovery/ratings/${rating.id}/moderate`)
      .set(auth(adminToken))
      .send({ is_hidden: true, hidden_reason: 'Policy violation' });
    expect(moderate.status).toBe(200);
    expect(moderate.body.success).toBe(true);

    const adminSummary = await request(app.getHttpServer())
      .get('/admin/discovery/ratings/summary')
      .set(auth(adminToken))
      .query({ vendor_id: vendorId });
    expect(adminSummary.status).toBe(200);
    expect(adminSummary.body.success).toBe(true);
    expect(adminSummary.body.data).toHaveProperty('hidden_count');
  });

  it('EP-93/94: admin discovery analytics contract fields', async () => {
    const analytics = await request(app.getHttpServer())
      .get('/admin/discovery/analytics')
      .set(auth(adminToken))
      .query({
        tenant_id: tenantId,
        from: new Date(Date.now() - 2 * 24 * 60 * 60 * 1000).toISOString().slice(0, 10),
        to: new Date().toISOString().slice(0, 10),
      });
    expect(analytics.status).toBe(200);
    expect(analytics.body.success).toBe(true);
    expect(Array.isArray(analytics.body.data.top_vendors)).toBe(true);
    if (analytics.body.data.top_vendors.length > 0) {
      expect(analytics.body.data.top_vendors[0]).toHaveProperty('vendor_profile_id');
    }

    const exportCsv = await request(app.getHttpServer())
      .get('/admin/discovery/analytics/export')
      .set(auth(adminToken))
      .query({
        tenant_id: tenantId,
        from: new Date(Date.now() - 2 * 24 * 60 * 60 * 1000).toISOString().slice(0, 10),
        to: new Date().toISOString().slice(0, 10),
      });
    expect(exportCsv.status).toBe(200);
    expect(exportCsv.text).toContain('Vendor Profile ID');
  });
});

