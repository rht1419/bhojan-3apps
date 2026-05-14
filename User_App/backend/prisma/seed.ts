/**
 * Bhojan Prisma seed v2 — multi-tenant exclusive vendors (see prisma/SEED_DATA_PLAN.md).
 * Run after empty DB: `npx prisma migrate reset` (runs migrations + this seed).
 */
import { randomUUID } from 'crypto';
import {
  AppModule,
  AuditAction,
  AuditModule,
  FoodType,
  Prisma,
  PrismaClient,
  PromotionTargetType,
  Role,
  SubsidyType,
  UploadStatus,
} from '@prisma/client';
import bcrypt from 'bcrypt';

const prisma = new PrismaClient();

const PASSWORD_PLAIN = 'Test@1234';
const PASSWORD_SALT_ROUNDS = 12;

type TenantDef = {
  code: string;
  name: string;
  domain: string;
  schema_name: string;
  city: string;
  campus: string;
  vendorCount: number;
  subsidyPerMeal: string;
  walletEnabled: boolean;
  subsidyType: SubsidyType;
  secondSite: boolean;
};

const TENANTS: TenantDef[] = [
  { code: 'CAPG', name: 'Capgemini', domain: 'capgemini.bhojan.seed', schema_name: 'capgemini_campus', city: 'Bengaluru', campus: 'Manyata', vendorCount: 8, subsidyPerMeal: '65.00', walletEnabled: false, subsidyType: SubsidyType.FLAT, secondSite: false },
  { code: 'INFY', name: 'Infosys', domain: 'infosys.bhojan.seed', schema_name: 'infosys_campus', city: 'Bengaluru', campus: 'Electronic City', vendorCount: 7, subsidyPerMeal: '80.00', walletEnabled: true, subsidyType: SubsidyType.FLAT, secondSite: true },
  { code: 'TCS', name: 'Tata Consultancy Services', domain: 'tcs.bhojan.seed', schema_name: 'tcs_campus', city: 'Mumbai', campus: 'Powai', vendorCount: 10, subsidyPerMeal: '75.00', walletEnabled: true, subsidyType: SubsidyType.FLAT, secondSite: true },
  { code: 'WIPR', name: 'Wipro', domain: 'wipro.bhojan.seed', schema_name: 'wipro_campus', city: 'Bengaluru', campus: 'Whitefield', vendorCount: 6, subsidyPerMeal: '70.00', walletEnabled: true, subsidyType: SubsidyType.FLAT, secondSite: false },
  { code: 'HCL', name: 'HCL Technologies', domain: 'hcl.bhojan.seed', schema_name: 'hcl_campus', city: 'Noida', campus: 'Sector 126', vendorCount: 9, subsidyPerMeal: '68.00', walletEnabled: true, subsidyType: SubsidyType.FLAT, secondSite: false },
  { code: 'ACCN', name: 'Accenture', domain: 'accenture.bhojan.seed', schema_name: 'accenture_campus', city: 'Bengaluru', campus: 'ORR', vendorCount: 8, subsidyPerMeal: '72.00', walletEnabled: true, subsidyType: SubsidyType.PERCENTAGE, secondSite: true },
  { code: 'IBM', name: 'IBM', domain: 'ibm.bhojan.seed', schema_name: 'ibm_campus', city: 'Bengaluru', campus: 'EGL', vendorCount: 7, subsidyPerMeal: '78.00', walletEnabled: true, subsidyType: SubsidyType.FLAT, secondSite: false },
  { code: 'CTS', name: 'Cognizant', domain: 'cognizant.bhojan.seed', schema_name: 'cognizant_campus', city: 'Chennai', campus: 'Sholinganallur', vendorCount: 10, subsidyPerMeal: '74.00', walletEnabled: true, subsidyType: SubsidyType.FLAT, secondSite: true },
  { code: 'TECHM', name: 'Tech Mahindra', domain: 'techmahindra.bhojan.seed', schema_name: 'techm_campus', city: 'Pune', campus: 'Hinjewadi', vendorCount: 5, subsidyPerMeal: '60.00', walletEnabled: false, subsidyType: SubsidyType.FLAT, secondSite: false },
  { code: 'LTIM', name: 'LTIMindtree', domain: 'ltimindtree.bhojan.seed', schema_name: 'ltim_campus', city: 'Mumbai', campus: 'Airoli', vendorCount: 8, subsidyPerMeal: '66.00', walletEnabled: true, subsidyType: SubsidyType.FLAT, secondSite: false },
];

/** Stall suffixes — combined as `{name} — {suffix}` */
const VENDOR_STALLS: Record<string, string[]> = {
  CAPG: ['Manyata Main Mess', 'South Indian Express', 'Global Grill & Bowls', 'Fresh & Green Salad Bar', 'Chai & Snack Corner', 'Dosa & Tiffin House', 'Café Arabica', 'North Indian Thali'],
  INFY: ['Food Court Alpha', 'Global Kitchen', 'Dosa Delight', 'Protein Bar', 'Chai Point', 'Salad Station', 'Grill House'],
  TCS: ['Powai Main Mess', 'South Spice', 'Continental Corner', 'Juice & Shake', 'Tiffin Express', 'BBQ & Grill', 'Veg Thali House', 'Snack Arena', 'Coffee Co', 'Night Shift Café'],
  WIPR: ['Tower A Mess', 'Karnataka Kitchen', 'Sandwich Lab', 'Juice Bar', 'Tiffin Counter', 'Coffee Day'],
  HCL: ['Noida Food Court', 'North Indian', 'Chinese Wok', 'Chaat Corner', 'Healthy Bowls', 'Breakfast Club', 'Grill & Curry', 'Beverage Bay', 'Snack Stack'],
  ACCN: ['ORR Central Mess', 'Salad Co', 'Thali House', 'Café Mocha', 'Asian Fusion', 'Tiffin Time', 'Juice Lab', 'Evening Snacks'],
  IBM: ['EGL Food Court', 'Global Cuisine', 'South Indian', 'Continental', 'Sandwich & More', 'Coffee Lounge', 'Grill'],
  CTS: ['Sholinganallur Mess', 'Chettinad Kitchen', 'Chinese Express', 'Juice World', 'Tiffin Box', 'Pizza & Pasta', 'Biryani House', 'Café', 'Salads', 'Snack Zone'],
  TECHM: ['Hinjewadi Main', 'Maharashtrian Thali', 'Multi-cuisine', 'Chai & Pakoda', 'Coffee Bar'],
  LTIM: ['Airoli Mess', 'Coastal Kitchen', 'North Indian', 'Café', 'Healthy Meals', 'Tiffin Service', 'Juice Bar', 'Evening Bites'],
};

const ALL_MODULES: AppModule[] = [
  AppModule.AUTH,
  AppModule.VENDOR,
  AppModule.ORDER,
  AppModule.MENU,
  AppModule.REPORT,
  AppModule.SETTINGS,
  AppModule.EMPLOYEE,
  AppModule.DELEGATION,
  AppModule.TENANT,
  AppModule.SESSION,
  AppModule.FINANCE,
  AppModule.DISCOVERY,
  AppModule.MENU_MGMT,
  AppModule.RATINGS,
  AppModule.PROMOTIONS,
  AppModule.SSO,
];

function buildPermissions(role: Role, module: AppModule) {
  if (role === Role.SUPER_ADMIN) {
    return { can_create: true, can_read: true, can_update: true, can_delete: true };
  }
  if (role === Role.TECH_ADMIN) {
    const techModules = new Set<AppModule>([
      AppModule.SETTINGS,
      AppModule.TENANT,
      AppModule.SESSION,
      AppModule.REPORT,
      AppModule.AUTH,
      AppModule.DISCOVERY,
      AppModule.SSO,
    ]);
    const allowed = techModules.has(module);
    return { can_create: allowed, can_read: allowed, can_update: allowed, can_delete: allowed };
  }
  if (role === Role.OPS_ADMIN) {
    const opsModules = new Set<AppModule>([
      AppModule.AUTH,
      AppModule.VENDOR,
      AppModule.EMPLOYEE,
      AppModule.ORDER,
      AppModule.REPORT,
      AppModule.DELEGATION,
      AppModule.SESSION,
      AppModule.DISCOVERY,
      AppModule.PROMOTIONS,
      AppModule.MENU_MGMT,
      AppModule.RATINGS,
    ]);
    const allowed = opsModules.has(module);
    return {
      can_create: allowed,
      can_read: allowed,
      can_update: allowed,
      can_delete: module === AppModule.VENDOR || module === AppModule.EMPLOYEE || module === AppModule.SESSION,
    };
  }
  if (role === Role.VENDOR) {
    return {
      can_create: module === AppModule.MENU,
      can_read: module === AppModule.MENU || module === AppModule.ORDER || module === AppModule.REPORT,
      can_update: module === AppModule.MENU || module === AppModule.ORDER,
      can_delete: module === AppModule.MENU,
    };
  }
  if (role === Role.USER || role === Role.GUEST) {
    return {
      can_create: module === AppModule.ORDER,
      can_read: module === AppModule.AUTH || module === AppModule.ORDER || module === AppModule.DISCOVERY,
      can_update: module === AppModule.AUTH || module === AppModule.ORDER,
      can_delete: false,
    };
  }
  return { can_create: false, can_read: false, can_update: false, can_delete: false };
}

async function seedRolePermissions() {
  for (const role of [Role.SUPER_ADMIN, Role.TECH_ADMIN, Role.OPS_ADMIN, Role.VENDOR, Role.USER, Role.GUEST]) {
    for (const module of ALL_MODULES) {
      const perms = buildPermissions(role, module);
      await prisma.rolePermission.upsert({
        where: { role_module: { role, module } },
        update: perms,
        create: { role, module, ...perms },
      });
    }
  }
}

/** Unique 10-digit Indian-style mobile after country code +91 */
function phoneSeq(n: number): string {
  return `+91${String(6000000000 + n)}`;
}

function gstinForIndex(i: number): string {
  const n = String(100000 + i).padStart(6, '0');
  return `29AAAA${n}F1Z5`;
}

function fssaiForIndex(i: number): string {
  return `1${String(1000000000000 + i).slice(1, 14)}`;
}

type SeededTenantCtx = {
  def: TenantDef;
  tenant: { id: string; name: string };
  primarySite: { id: string };
  annexSite: { id: string } | null;
  opsUserId: string;
  employeeIds: string[];
  vendorProfileIds: string[];
};

const SEED_COMPANY_CODES = TENANTS.map((d) => d.code);

/**
 * Removes a prior v2 seed run (same company_code rows) so `prisma db seed` is idempotent.
 * Safe only for dev DBs that use this seed; does not touch tenants outside SEED_COMPANY_CODES.
 */
async function wipePreviousBhojanSeed() {
  let existing: { id: string }[];
  try {
    existing = await prisma.tenant.findMany({
      where: { company_code: { in: SEED_COMPANY_CODES } },
      select: { id: true },
    });
  } catch (e) {
    if (e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2021') {
      console.error(
        '[seed] Database tables are missing. Apply the schema first (e.g. `npx prisma migrate deploy` or `npx prisma db push`), then run `npx prisma db seed`.',
      );
    }
    throw e;
  }
  const tenantIds = existing.map((t) => t.id);
  if (tenantIds.length === 0) {
    return;
  }
  console.log(`Wiping previous seed: ${tenantIds.length} tenant(s) by company_code [${SEED_COMPANY_CODES.join(', ')}]`);

  const tenantUsers = await prisma.user.findMany({
    where: { tenant_id: { in: tenantIds } },
    select: { id: true },
  });
  const tuIds = tenantUsers.map((u) => u.id);

  const vendorProfiles = await prisma.vendorProfile.findMany({
    where: { user_id: { in: tuIds } },
    select: { id: true },
  });
  const vpIds = vendorProfiles.map((v) => v.id);

  const guestWipeIds = (
    await prisma.user.findMany({
      where: { role: Role.GUEST, full_name: { startsWith: 'Guest Explorer' } },
      select: { id: true },
    })
  ).map((g) => g.id);
  const platformAdminIds = (
    await prisma.user.findMany({
      where: { email: { in: ['super@bhojan.app', 'tech@bhojan.app'] } },
      select: { id: true },
    })
  ).map((u) => u.id);
  const anySeedUserIds = [...new Set([...tuIds, ...guestWipeIds, ...platformAdminIds])];

  await prisma.$transaction(async (tx) => {
    await tx.promotionEvent.deleteMany({
      where: { promotion: { tenant_id: { in: tenantIds } } },
    });
    await tx.promotion.deleteMany({ where: { tenant_id: { in: tenantIds } } });

    await tx.auditLog.deleteMany({
      where: { OR: [{ tenant_id: { in: tenantIds } }, { user_id: { in: anySeedUserIds } }] },
    });

    await tx.ssoDeactivationEvent.deleteMany({
      where: { OR: [{ tenant_id: { in: tenantIds } }, { user_id: { in: anySeedUserIds } }] },
    });

    await tx.bulkUploadLog.deleteMany({ where: { tenant_id: { in: tenantIds } } });
    await tx.guestUpgradeRequest.deleteMany({ where: { tenant_id: { in: tenantIds } } });

    await tx.vendorSuspensionLog.deleteMany({
      where: { OR: [{ vendor_id: { in: vpIds } }, { actioned_by: { in: tuIds } }] },
    });

    await tx.delegation.deleteMany({
      where: {
        OR: [{ delegator_id: { in: anySeedUserIds } }, { delegatee_id: { in: anySeedUserIds } }],
      },
    });

    await tx.tenantVendorMapping.updateMany({
      where: { tenant_id: { in: tenantIds } },
      data: { created_by_admin: null },
    });

    await tx.menuConstraint.updateMany({
      where: { tenant_id: { in: tenantIds } },
      data: { created_by: null },
    });

    await tx.employeeRoster.updateMany({
      where: { tenant_id: { in: tenantIds } },
      data: { uploaded_by: null },
    });

    await tx.ratingFlag.deleteMany({
      where: { rating: { vendor_id: { in: vpIds } } },
    });
    await tx.vendorRating.updateMany({
      where: { hidden_by: { in: anySeedUserIds } },
      data: { hidden_by: null, hidden_reason: null, hidden_at: null, is_hidden: false },
    });
    await tx.vendorRating.deleteMany({
      where: { OR: [{ user_id: { in: tuIds } }, { vendor_id: { in: vpIds } }] },
    });

    await tx.userFavourite.deleteMany({
      where: { OR: [{ user_id: { in: tuIds } }, { vendor_id: { in: vpIds } }] },
    });

    await tx.promotionEvent.deleteMany({ where: { user_id: { in: anySeedUserIds } } });
    await tx.ratingFlag.deleteMany({ where: { flagged_by: { in: anySeedUserIds } } });

    await tx.user.updateMany({
      where: { default_tenant_id: { in: tenantIds } },
      data: { default_tenant_id: null, default_site_id: null, default_vendor_id: null },
    });
    await tx.user.deleteMany({
      where: { role: Role.GUEST, full_name: { startsWith: 'Guest Explorer' } },
    });

    await tx.user.deleteMany({
      where: { email: { in: ['super@bhojan.app', 'tech@bhojan.app'] } },
    });

    await tx.user.deleteMany({ where: { tenant_id: { in: tenantIds } } });

    await tx.tenant.deleteMany({ where: { id: { in: tenantIds } } });
  });

  console.log('Wipe complete.');
}

const VEG_ONLY_CUISINES = ['South Indian', 'Café', 'Healthy'];

async function seedVendorMenu(vendorId: string, cuisine: string) {
  const isVegOnly = VEG_ONLY_CUISINES.includes(cuisine);
  const cats = ['Meals', 'Breakfast', 'Beverages'];
  const catRows: { id: string; name: string }[] = [];
  for (let c = 0; c < cats.length; c++) {
    const cat = await prisma.menuCategory.create({
      data: { vendor_id: vendorId, name: cats[c], display_order: c + 1 },
    });
    catRows.push({ id: cat.id, name: cat.name });
  }
  const itemTemplates: { catIdx: number; name: string; price: string; food: FoodType; desc: string }[] = [
    { catIdx: 0, name: 'Thali Meal', price: '120.00', food: FoodType.VEG, desc: 'Complete meal with roti, dal, sabzi, rice' },
    { catIdx: 0, name: 'Curry Bowl', price: '95.00', food: FoodType.NON_VEG, desc: 'Chef special curry with rice' },
    { catIdx: 0, name: 'Paneer Combo', price: '110.00', food: FoodType.VEG, desc: 'Paneer dish with bread and salad' },
    { catIdx: 1, name: 'Idli Sambar', price: '45.00', food: FoodType.VEG, desc: 'Soft idlis with sambar' },
    { catIdx: 1, name: 'Masala Dosa', price: '65.00', food: FoodType.VEG, desc: 'Crisp dosa with potato masala' },
    { catIdx: 2, name: 'Masala Chai', price: '15.00', food: FoodType.VEG, desc: 'Spiced tea' },
    { catIdx: 2, name: 'Fresh Juice', price: '50.00', food: FoodType.VEG, desc: 'Seasonal fruit juice' },
  ].filter(t => !isVegOnly || t.food !== FoodType.NON_VEG);
  let order = 1;
  const createdItems: { id: string }[] = [];
  for (const t of itemTemplates) {
    const catId = catRows[t.catIdx].id;
    const item = await prisma.menuItem.create({
      data: {
        vendor_id: vendorId,
        category_id: catId,
        name: t.name,
        base_price: new Prisma.Decimal(t.price),
        food_type: t.food,
        description: t.desc,
        display_order: order++,
        attributes: { calories_kcal: 350, protein_g: 12, spice_level: 1, is_healthy: t.food === FoodType.VEG },
      },
    });
    createdItems.push({ id: item.id });
  }
  if (createdItems[0]) {
    await prisma.itemVariant.createMany({
      data: [
        { item_id: createdItems[0].id, name: 'Regular', price_delta: new Prisma.Decimal('0') },
        { item_id: createdItems[0].id, name: 'Large', price_delta: new Prisma.Decimal('25') },
      ],
    });
    await prisma.itemAddon.create({
      data: { item_id: createdItems[0].id, name: 'Extra Raita', price: new Prisma.Decimal('12') },
    });
  }
}

async function main() {
  await wipePreviousBhojanSeed();

  const password_hash = await bcrypt.hash(PASSWORD_PLAIN, PASSWORD_SALT_ROUNDS);

  await seedRolePermissions();

  const ctxs: SeededTenantCtx[] = [];
  let vendorGlobalIdx = 0;
  let phoneCounter = 0;
  const nextPhone = () => phoneSeq(phoneCounter++);

  for (const def of TENANTS) {
    const tenant = await prisma.tenant.create({
      data: {
        name: def.name,
        company_code: def.code,
        domain: def.domain,
        schema_name: def.schema_name,
        is_active: true,
      },
    });

    await prisma.tenantSettings.create({
      data: {
        tenant_id: tenant.id,
        subsidy_per_meal: new Prisma.Decimal(def.subsidyPerMeal),
        subsidy_per_day_limit: new Prisma.Decimal(def.subsidyPerMeal).mul(2),
        subsidy_reset_cycle: 'DAILY',
        meal_window_start: '07:00',
        meal_window_end: '22:00',
        wallet_enabled: def.walletEnabled,
        max_wallet_balance: def.walletEnabled ? new Prisma.Decimal('2500.00') : new Prisma.Decimal('0'),
        subsidy_type: def.subsidyType,
        ordering_windows: [{ slot: 'lunch', from: '11:00', to: '14:00' }, { slot: 'dinner', from: '18:00', to: '21:00' }],
        allowed_meal_types: ['BREAKFAST', 'LUNCH', 'DINNER'],
        is_discovery_enabled: true,
        config: { campus: def.campus },
      },
    });

    const primarySite = await prisma.tenantSite.create({
      data: {
        tenant_id: tenant.id,
        name: `${def.name} — Main cafeteria`,
        city: def.city,
        building: 'Main',
        floor: 'Ground',
        display_order: 1,
      },
    });

    let annexSite: { id: string } | null = null;
    if (def.secondSite) {
      annexSite = await prisma.tenantSite.create({
        data: {
          tenant_id: tenant.id,
          name: `${def.name} — Annex food court`,
          city: def.city,
          building: 'Annex',
          floor: '1',
          display_order: 2,
        },
      });
    }

    const opsUser = await prisma.user.create({
      data: {
        full_name: `${def.name} OPS Admin`,
        phone: nextPhone(),
        email: `ops@${def.domain}`,
        role: Role.OPS_ADMIN,
        tenant_id: tenant.id,
        password_hash,
        is_employee: false,
        is_verified: true,
        is_active: true,
      },
    });
    await prisma.userProfile.create({
      data: { user_id: opsUser.id, full_name: opsUser.full_name, department: 'Operations' },
    });

    const employeeIds: string[] = [];
    for (let e = 1; e <= 7; e++) {
      const empId = `${def.code}-EMP-${String(e).padStart(3, '0')}`;
      const emp = await prisma.user.create({
        data: {
          full_name: `${def.name} Employee ${String(e).padStart(3, '0')}`,
          phone: nextPhone(),
          email: `emp${String(e).padStart(3, '0')}@${def.domain}`,
          role: Role.USER,
          tenant_id: tenant.id,
          employee_id: empId,
          is_employee: true,
          is_verified: true,
          is_active: true,
          password_hash,
        },
      });
      await prisma.userProfile.create({
        data: {
          user_id: emp.id,
          full_name: emp.full_name,
          employee_id: empId,
          department: e % 2 === 0 ? 'Operations' : 'Engineering',
          floor: `${(e % 3) + 1}`,
          building: 'Block A',
        },
      });
      employeeIds.push(emp.id);

      await prisma.employeeRoster.create({
        data: {
          tenant_id: tenant.id,
          employee_id: empId,
          email: `emp${String(e).padStart(3, '0')}@${def.domain}`,
          full_name: emp.full_name,
          department: e % 2 === 0 ? 'Operations' : 'Engineering',
          is_active: true,
          uploaded_by: opsUser.id,
        },
      });
    }

    const stalls = VENDOR_STALLS[def.code];
    if (!stalls || stalls.length < def.vendorCount) {
      throw new Error(`Vendor stall list missing or short for ${def.code}`);
    }

    const vendorProfileIds: string[] = [];
    const cuisines = ['North Indian', 'South Indian', 'Multi-Cuisine', 'Chinese', 'Continental', 'Café', 'Healthy'];

    for (let v = 0; v < def.vendorCount; v++) {
      const gIdx = vendorGlobalIdx++;
      const businessName = `${def.name} — ${stalls[v]}`;
      const cuisine = cuisines[v % cuisines.length];

      const vUser = await prisma.user.create({
        data: {
          full_name: `${stalls[v]} Owner`,
          phone: nextPhone(),
          email: `vendor.${def.code.toLowerCase()}.${v}@${def.domain}`,
          role: Role.VENDOR,
          tenant_id: tenant.id,
          password_hash,
          is_employee: false,
          is_verified: true,
          is_active: true,
        },
      });
      await prisma.userProfile.create({
        data: { user_id: vUser.id, full_name: vUser.full_name },
      });

      const vp = await prisma.vendorProfile.create({
        data: {
          user_id: vUser.id,
          business_name: businessName,
          business_address: `${def.campus}, ${def.city}`,
          city: def.city,
          state: def.city === 'Mumbai' || def.city === 'Pune' ? 'Maharashtra' : def.city === 'Chennai' ? 'Tamil Nadu' : def.city === 'Noida' ? 'Uttar Pradesh' : 'Karnataka',
          pincode: '560001',
          gstin: gstinForIndex(gIdx),
          fssai_number: fssaiForIndex(gIdx),
          bank_name: 'HDFC Bank',
          account_number: String(100000000000 + gIdx),
          ifsc_code: 'HDFC0001234',
          is_verified: true,
          cuisine,
          category: 'Food Court',
          description: `${cuisine} meals at ${def.name} campus.`,
          banner_url: `https://placehold.co/800x300/2E7D32/white?text=${encodeURIComponent(stalls[v].slice(0, 18))}`,
          logo_url: `https://placehold.co/120x120/1565C0/white?text=${def.code}`,
          accepts_orders: true,
        },
      });
      vendorProfileIds.push(vp.id);

      for (let day = 0; day <= 6; day++) {
        await prisma.vendorSchedule.create({
          data: {
            vendor_id: vp.id,
            day_of_week: day,
            open_time: '03:30',
            close_time: '10:30',
            is_closed: day === 6,
          },
        });
      }

      const siteId = annexSite && v % 2 === 1 ? annexSite.id : primarySite.id;
      await prisma.tenantVendorMapping.create({
        data: {
          tenant_id: tenant.id,
          site_id: siteId,
          vendor_id: vp.id,
          display_order: v + 1,
          is_featured: v === 0,
          is_visible: true,
          created_by_admin: opsUser.id,
        },
      });

      await seedVendorMenu(vp.id, cuisine);
    }

    ctxs.push({
      def,
      tenant,
      primarySite,
      annexSite,
      opsUserId: opsUser.id,
      employeeIds,
      vendorProfileIds,
    });
  }

  const firstTenantId = ctxs[0].tenant.id;
  const superUser = await prisma.user.create({
    data: {
      full_name: 'Platform Super Admin',
      phone: nextPhone(),
      email: 'super@bhojan.app',
      role: Role.SUPER_ADMIN,
      tenant_id: firstTenantId,
      employee_id: 'BH-SUPER-001',
      is_employee: false,
      is_verified: true,
      is_active: true,
      password_hash,
    },
  });
  await prisma.userProfile.create({
    data: { user_id: superUser.id, full_name: superUser.full_name },
  });

  const techUser = await prisma.user.create({
    data: {
      full_name: 'Platform Technology Admin',
      phone: nextPhone(),
      email: 'tech@bhojan.app',
      role: Role.TECH_ADMIN,
      tenant_id: firstTenantId,
      employee_id: 'BH-TECH-001',
      is_employee: false,
      is_verified: true,
      is_active: true,
      password_hash,
    },
  });
  await prisma.userProfile.create({
    data: { user_id: techUser.id, full_name: techUser.full_name },
  });

  const guestIds: string[] = [];
  for (let g = 0; g < 10; g++) {
    const tctx = ctxs[g % ctxs.length];
    const guest = await prisma.user.create({
      data: {
        full_name: `Guest Explorer ${g + 1}`,
        phone: nextPhone(),
        email: null,
        role: Role.GUEST,
        tenant_id: null,
        password_hash,
        is_employee: false,
        is_verified: true,
        is_active: true,
        default_tenant_id: tctx.tenant.id,
        default_site_id: tctx.primarySite.id,
        default_vendor_id: tctx.vendorProfileIds[0] ?? null,
      },
    });
    await prisma.userProfile.create({
      data: {
        user_id: guest.id,
        full_name: guest.full_name,
        preferences: { dietary: 'NONE', notifications: { order: true, promo: true }, language: 'en' },
      },
    });
    guestIds.push(guest.id);
  }

  const promoStart = new Date('2026-01-01');
  const promoEnd = new Date('2028-12-31');

  for (const c of ctxs) {
    const v0 = c.vendorProfileIds[0];
    const v1 = c.vendorProfileIds[1] ?? v0;
    const firstItem = await prisma.menuItem.findFirst({
      where: { vendor_id: v0 },
      orderBy: { display_order: 'asc' },
    });
    const siteForPromo = c.annexSite?.id ?? c.primarySite.id;

    await prisma.promotion.create({
      data: {
        tenant_id: c.tenant.id,
        site_id: null,
        title: `${c.def.name} — Welcome to campus dining on Bhojan`,
        image_url: `https://placehold.co/800x300/37474F/white?text=${encodeURIComponent(c.def.code)}+Welcome`,
        cta_text: 'Browse vendors',
        target_type: PromotionTargetType.VENDOR,
        target_id: v0,
        start_at: promoStart,
        end_at: promoEnd,
        is_active: true,
        display_order: 0,
        created_by: superUser.id,
      },
    });

    await prisma.promotion.create({
      data: {
        tenant_id: c.tenant.id,
        site_id: siteForPromo,
        title: `Featured: ${c.def.name} — try today’s specials`,
        image_url: 'https://placehold.co/800x300/FF6B35/white?text=Featured',
        cta_text: 'View menu',
        target_type: PromotionTargetType.VENDOR,
        target_id: v1,
        start_at: promoStart,
        end_at: promoEnd,
        is_active: true,
        display_order: 1,
        created_by: c.opsUserId,
      },
    });

    if (firstItem) {
      await prisma.promotion.create({
        data: {
          tenant_id: c.tenant.id,
          site_id: c.primarySite.id,
          title: `${c.def.name} — Spotlight dish`,
          image_url: 'https://placehold.co/800x300/1B5E20/white?text=Spotlight+Dish',
          cta_text: 'Add to cart',
          target_type: PromotionTargetType.MENU_ITEM,
          target_id: firstItem.id,
          start_at: promoStart,
          end_at: promoEnd,
          is_active: true,
          display_order: 2,
          created_by: superUser.id,
        },
      });
    }
  }

  for (const c of ctxs) {
    const emp0 = c.employeeIds[0];
    const v0 = c.vendorProfileIds[0];
    const v1 = c.vendorProfileIds[1];
    if (emp0 && v0) {
      await prisma.userFavourite.create({ data: { user_id: emp0, vendor_id: v0 } });
    }
    if (emp0 && v1) {
      await prisma.userFavourite.create({ data: { user_id: emp0, vendor_id: v1 } });
    }
    const emp1 = c.employeeIds[1];
    if (emp1 && v0) {
      await prisma.vendorRating.create({
        data: {
          user_id: emp1,
          vendor_id: v0,
          order_id: `seed-v2-ord-${c.def.code}-${emp1.slice(0, 8)}`,
          rating: 4 + (TENANTS.indexOf(c.def) % 2),
          review: 'Seeded review — good food and quick service.',
        },
      });
    }
  }

  await prisma.bulkUploadLog.create({
    data: {
      tenant_id: firstTenantId,
      uploaded_by: ctxs[0].opsUserId,
      file_name: 'employee_roster_v2.csv',
      gcs_path: 'seed/v2/employee_roster.csv',
      total_records: 70,
      success_count: 70,
      failed_count: 0,
      status: UploadStatus.COMPLETED,
    },
  });

  await prisma.auditLog.createMany({
    data: [
      {
        id: randomUUID(),
        user_id: superUser.id,
        tenant_id: firstTenantId,
        action: AuditAction.ADMIN_LOGIN,
        module: AuditModule.AUTH,
        metadata: { source: 'seed-v2' },
      },
      {
        id: randomUUID(),
        user_id: guestIds[0] ?? superUser.id,
        tenant_id: firstTenantId,
        action: AuditAction.GUEST_REGISTER,
        module: AuditModule.AUTH,
        metadata: { source: 'seed-v2' },
      },
    ],
    skipDuplicates: true,
  });

  console.log(
    `Seed v2 complete: ${TENANTS.length} tenants, ${vendorGlobalIdx} vendors, 70 employees, 10 guests, 10 OPS, super+tech. Password for users: ${PASSWORD_PLAIN}`,
  );
}

main()
  .catch((e) => {
    console.error(e);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
