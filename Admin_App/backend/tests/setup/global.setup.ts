import * as path from 'path'
import * as fs from 'fs'
import * as dotenv from 'dotenv'
import { PrismaClient, Role, FoodType, PromotionTargetType, SubsidyType, PromotionEventType } from '@prisma/client'
import jwt from 'jsonwebtoken'

dotenv.config({ path: path.resolve(__dirname, '../../.env') })

export default async function globalSetup(): Promise<void> {
  const prisma = new PrismaClient()
  const jwtSecret = process.env.JWT_SECRET

  if (!jwtSecret) throw new Error('JWT_SECRET not set in .env — cannot sign test tokens')

  const uid = `pw-${Date.now()}`

  const makePhone = (seed: number) => `+91${`${Date.now()}${seed}`.slice(-10)}`

  const tenant = await prisma.tenant.create({
    data: { name: `Tenant ${uid}`, domain: `${uid}.example.com`, is_active: true },
  })

  await prisma.tenantSettings.create({
    data: {
      tenant_id: tenant.id,
      subsidy_per_meal: 50,
      subsidy_type: SubsidyType.FLAT,
      meal_window_start: '09:00',
      meal_window_end: '18:00',
      is_discovery_enabled: true,
    },
  })

  const site = await prisma.tenantSite.create({
    data: { tenant_id: tenant.id, name: `B6 ${uid}`, city: 'Mumbai', building: 'B6', floor: '1st', is_active: true },
  })

  const site2 = await prisma.tenantSite.create({
    data: { tenant_id: tenant.id, name: `B2 ${uid}`, city: 'Mumbai', building: 'B2', floor: 'GF', is_active: true },
  })

  const admin = await prisma.user.create({
    data: { phone: makePhone(1), full_name: 'PW Ops Admin', role: Role.OPS_ADMIN, tenant_id: tenant.id, is_active: true, is_verified: true },
  })

  const guest = await prisma.user.create({
    data: { phone: makePhone(2), full_name: 'PW Guest', role: Role.GUEST, tenant_id: tenant.id, is_active: true, is_verified: true },
  })

  const user = await prisma.user.create({
    data: { phone: makePhone(3), full_name: 'PW Employee', role: Role.USER, tenant_id: tenant.id, is_active: true, is_verified: true, is_employee: true },
  })

  const vendorUser = await prisma.user.create({
    data: { phone: makePhone(4), full_name: 'PW Vendor', role: Role.VENDOR, tenant_id: tenant.id, is_active: true, is_verified: true },
  })

  const vendorProfile = await prisma.vendorProfile.create({
    data: { user_id: vendorUser.id, business_name: `Vendor ${uid}`, cuisine: 'North Indian', is_open: true, accepts_orders: true },
  })

  const category = await prisma.menuCategory.create({
    data: { vendor_id: vendorProfile.id, name: `Main ${uid}`, is_active: true },
  })

  const item = await prisma.menuItem.create({
    data: {
      vendor_id: vendorProfile.id,
      category_id: category.id,
      name: `Paneer Bowl ${uid}`,
      base_price: 120,
      food_type: FoodType.VEG,
      is_active: true,
      is_available: true,
      attributes: { calories_kcal: 320, protein_g: 18, is_healthy: true },
    },
  })

  const mapping = await prisma.tenantVendorMapping.create({
    data: {
      tenant_id: tenant.id,
      site_id: site.id,
      vendor_id: vendorProfile.id,
      is_visible: true,
      is_featured: true,
      created_by_admin: admin.id,
    },
  })

  const promotion = await prisma.promotion.create({
    data: {
      tenant_id: tenant.id,
      site_id: site.id,
      title: `Lunch Offer ${uid}`,
      image_url: 'https://example.com/banner.jpg',
      target_type: PromotionTargetType.VENDOR,
      target_id: vendorProfile.id,
      start_at: new Date(Date.now() - 60_000),
      end_at: new Date(Date.now() + 60 * 60 * 1000),
      created_by: admin.id,
    },
  })

  await prisma.promotionEvent.createMany({
    data: [
      { promotion_id: promotion.id, user_id: user.id, event_type: PromotionEventType.IMPRESSION },
      { promotion_id: promotion.id, user_id: user.id, event_type: PromotionEventType.CLICK },
    ],
  })

  const sign = (payload: object) => jwt.sign(payload, jwtSecret, { expiresIn: '24h' })

  const state = {
    tenantId: tenant.id,
    siteId: site.id,
    secondSiteId: site2.id,
    adminId: admin.id,
    guestId: guest.id,
    userId: user.id,
    vendorUserId: vendorUser.id,
    vendorId: vendorProfile.id,
    categoryId: category.id,
    itemId: item.id,
    mappingId: mapping.id,
    promotionId: promotion.id,
    adminToken: sign({ sub: admin.id, role: Role.OPS_ADMIN, tenant_id: tenant.id, is_employee: false }),
    guestToken: sign({ sub: guest.id, role: Role.GUEST, tenant_id: tenant.id, is_employee: false }),
    userToken: sign({ sub: user.id, role: Role.USER, tenant_id: tenant.id, is_employee: true }),
  }

  fs.writeFileSync(
    path.resolve(__dirname, '../.test-state.json'),
    JSON.stringify(state, null, 2),
  )

  console.log(`\n[PW Setup] Tenant=${tenant.id.slice(0, 8)} Site=${site.id.slice(0, 8)} Vendor=${vendorProfile.id.slice(0, 8)}\n`)

  await prisma.$disconnect()
}
