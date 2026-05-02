 
import {
  AppModule,
  AuditAction,
  AuditModule,
  ContactStatus,
  ContactType,
  FoodType,
  Prisma,
  PrismaClient,
  PromotionTargetType,
  Role,
  UploadStatus,
  UpgradeStatus,
} from '@prisma/client';
import bcrypt from 'bcrypt';

const prisma = new PrismaClient();

const PASSWORD_PLAIN = 'Test@1234';
const PASSWORD_SALT_ROUNDS = 12;

type SeedUser = {
  full_name: string;
  phone: string;
  email: string | null;
  role: Role;
  tenant_id: string | null;
  employee_id: string | null;
  is_employee: boolean;
  is_verified: boolean;
  is_active: boolean;
  is_suspended?: boolean;
};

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
      can_read: module === AppModule.AUTH || module === AppModule.ORDER,
      can_update: module === AppModule.AUTH || module === AppModule.ORDER,
      can_delete: false,
    };
  }

  return { can_create: false, can_read: false, can_update: false, can_delete: false };
}

async function main() {
  const password_hash = await bcrypt.hash(PASSWORD_PLAIN, PASSWORD_SALT_ROUNDS);

  const infosys = await prisma.tenant.upsert({
    where: { domain: 'infosys.com' },
    update: { name: 'Infosys Bangalore', schema_name: 'infosys_bangalore', is_active: true },
    create: {
      name: 'Infosys Bangalore',
      domain: 'infosys.com',
      schema_name: 'infosys_bangalore',
      logo_url: 'https://cdn.bhojan.app/tenants/infosys.png',
      is_active: true,
    },
  });

  const wipro = await prisma.tenant.upsert({
    where: { domain: 'wipro.com' },
    update: { name: 'Wipro Whitefield', schema_name: 'wipro_whitefield', is_active: true },
    create: {
      name: 'Wipro Whitefield',
      domain: 'wipro.com',
      schema_name: 'wipro_whitefield',
      logo_url: 'https://cdn.bhojan.app/tenants/wipro.png',
      is_active: true,
    },
  });

  const capgemini = await prisma.tenant.upsert({
    where: { domain: 'capgemini.com' },
    update: { name: 'Capgemini', schema_name: 'capgemini_manyata', is_active: true },
    create: {
      name: 'Capgemini',
      domain: 'capgemini.com',
      schema_name: 'capgemini_manyata',
      logo_url: 'https://cdn.bhojan.app/tenants/capgemini.png',
      is_active: true,
    },
  });

  const novanest = await prisma.tenant.upsert({
    where: { domain: 'novanest.in' },
    update: { name: 'NovaNest Technologies', schema_name: 'novanest_hsr', is_active: true },
    create: {
      name: 'NovaNest Technologies',
      domain: 'novanest.in',
      schema_name: 'novanest_hsr',
      logo_url: 'https://cdn.bhojan.app/tenants/novanest.png',
      is_active: true,
    },
  });

  const zenmatrix = await prisma.tenant.upsert({
    where: { domain: 'zenmatrix.io' },
    update: { name: 'ZenMatrix Systems', schema_name: 'zenmatrix_orbit', is_active: true },
    create: {
      name: 'ZenMatrix Systems',
      domain: 'zenmatrix.io',
      schema_name: 'zenmatrix_orbit',
      logo_url: 'https://cdn.bhojan.app/tenants/zenmatrix.png',
      is_active: true,
    },
  });

  await prisma.tenantSettings.upsert({
    where: { tenant_id: infosys.id },
    update: {},
    create: {
      tenant_id: infosys.id,
      subsidy_per_meal: new Prisma.Decimal('80.00'),
      subsidy_per_day_limit: new Prisma.Decimal('160.00'),
      subsidy_reset_cycle: 'DAILY',
      meal_window_start: '07:00',
      meal_window_end: '22:00',
      wallet_enabled: true,
      max_wallet_balance: new Prisma.Decimal('3000.00'),
      config: { campus: 'Electronic City' },
    },
  });

  await prisma.tenantSettings.upsert({
    where: { tenant_id: novanest.id },
    update: {},
    create: {
      tenant_id: novanest.id,
      subsidy_per_meal: new Prisma.Decimal('75.00'),
      subsidy_per_day_limit: new Prisma.Decimal('150.00'),
      subsidy_reset_cycle: 'DAILY',
      meal_window_start: '08:00',
      meal_window_end: '21:30',
      wallet_enabled: true,
      max_wallet_balance: new Prisma.Decimal('2800.00'),
      config: { campus: 'HSR Layout' },
    },
  });

  await prisma.tenantSettings.upsert({
    where: { tenant_id: zenmatrix.id },
    update: {},
    create: {
      tenant_id: zenmatrix.id,
      subsidy_per_meal: new Prisma.Decimal('85.00'),
      subsidy_per_day_limit: new Prisma.Decimal('170.00'),
      subsidy_reset_cycle: 'DAILY',
      meal_window_start: '07:30',
      meal_window_end: '22:00',
      wallet_enabled: true,
      max_wallet_balance: new Prisma.Decimal('3200.00'),
      config: { campus: 'Orbit Tech Park' },
    },
  });

  await prisma.tenantSettings.upsert({
    where: { tenant_id: wipro.id },
    update: {},
    create: {
      tenant_id: wipro.id,
      subsidy_per_meal: new Prisma.Decimal('70.00'),
      subsidy_per_day_limit: new Prisma.Decimal('140.00'),
      subsidy_reset_cycle: 'DAILY',
      meal_window_start: '07:30',
      meal_window_end: '21:30',
      wallet_enabled: true,
      max_wallet_balance: new Prisma.Decimal('2500.00'),
      config: { campus: 'Whitefield' },
    },
  });

  await prisma.tenantSettings.upsert({
    where: { tenant_id: capgemini.id },
    update: {},
    create: {
      tenant_id: capgemini.id,
      subsidy_per_meal: new Prisma.Decimal('60.00'),
      subsidy_per_day_limit: new Prisma.Decimal('120.00'),
      subsidy_reset_cycle: 'DAILY',
      meal_window_start: '08:00',
      meal_window_end: '21:00',
      wallet_enabled: false,
      max_wallet_balance: new Prisma.Decimal('0.00'),
      config: { campus: 'Manyata Tech Park' },
    },
  });

  const seedUsers: SeedUser[] = [
    {
      full_name: 'Platform Super Admin',
      phone: '+919999900001',
      email: 'super@bhojan.app',
      role: Role.SUPER_ADMIN,
      tenant_id: infosys.id,
      employee_id: 'INF-ADMIN-001',
      is_employee: false,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Operations Admin',
      phone: '+919999900002',
      email: 'ops@bhojan.app',
      role: Role.OPS_ADMIN,
      tenant_id: infosys.id,
      employee_id: 'INF-ADMIN-002',
      is_employee: false,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Technology Admin',
      phone: '+919999900003',
      email: 'tech@bhojan.app',
      role: Role.TECH_ADMIN,
      tenant_id: infosys.id,
      employee_id: 'INF-ADMIN-003',
      is_employee: false,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Infosys Employee 001',
      phone: '+919999900004',
      email: 'emp001@infosys.com',
      role: Role.USER,
      tenant_id: infosys.id,
      employee_id: 'INF-EMP-001',
      is_employee: true,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Wipro Employee 001',
      phone: '+919999900007',
      email: 'emp001@wipro.com',
      role: Role.USER,
      tenant_id: wipro.id,
      employee_id: 'WIP-EMP-001',
      is_employee: true,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Guest User',
      phone: '+919999900005',
      email: null,
      role: Role.GUEST,
      tenant_id: null,
      employee_id: null,
      is_employee: false,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Vendor Owner Infosys',
      phone: '+919999900006',
      email: 'vendor1@infosys.com',
      role: Role.VENDOR,
      tenant_id: infosys.id,
      employee_id: null,
      is_employee: false,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Vendor Owner Wipro',
      phone: '+919999900008',
      email: 'vendor2@wipro.com',
      role: Role.VENDOR,
      tenant_id: wipro.id,
      employee_id: null,
      is_employee: false,
      is_verified: true,
      is_active: true,
    },
    // ── Module 2 test users ──────────────────────────────────────────
    {
      full_name: 'Infosys Employee 002',
      phone: '+919999900010',
      email: 'seed010@infosys.com',
      role: Role.USER,
      tenant_id: infosys.id,
      employee_id: 'INF-EMP-002',
      is_employee: true,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Capgemini Employee 001',
      phone: '+919999900011',
      email: 'emp001@capgemini.com',
      role: Role.USER,
      tenant_id: capgemini.id,
      employee_id: 'CAP-EMP-001',
      is_employee: true,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Capgemini OPS Admin',
      phone: '+919999900015',
      email: 'ops@capgemini.com',
      role: Role.OPS_ADMIN,
      tenant_id: capgemini.id,
      employee_id: 'CAP-ADMIN-001',
      is_employee: false,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Green Bites Owner',
      phone: '+919999900013',
      email: 'greenbites@vendor.com',
      role: Role.VENDOR,
      tenant_id: infosys.id,
      employee_id: null,
      is_employee: false,
      is_verified: true,
      is_active: true,
    },
    {
      full_name: 'Spice Route Owner',
      phone: '+919999900014',
      email: 'spiceroute@vendor.com',
      role: Role.VENDOR,
      tenant_id: capgemini.id,
      employee_id: null,
      is_employee: false,
      is_verified: true,
      is_active: true,
    },
  ];

  const usersByPhone = new Map<string, Awaited<ReturnType<typeof prisma.user.upsert>>>();
  for (const user of seedUsers) {
    const upserted = await prisma.user.upsert({
      where: { phone: user.phone },
      update: {
        full_name: user.full_name,
        email: user.email,
        role: user.role,
        tenant_id: user.tenant_id,
        employee_id: user.employee_id,
        is_employee: user.is_employee,
        is_verified: user.is_verified,
        is_active: user.is_active,
        is_suspended: user.is_suspended ?? false,
        password_hash,
      },
      create: {
        full_name: user.full_name,
        phone: user.phone,
        email: user.email,
        role: user.role,
        tenant_id: user.tenant_id,
        employee_id: user.employee_id,
        is_employee: user.is_employee,
        is_verified: user.is_verified,
        is_active: user.is_active,
        is_suspended: user.is_suspended ?? false,
        password_hash,
      },
    });
    usersByPhone.set(user.phone, upserted);
  }

  for (const user of usersByPhone.values()) {
    await prisma.userProfile.upsert({
      where: { user_id: user.id },
      update: {
        full_name: user.full_name,
        employee_id: user.employee_id,
        department: user.role === Role.USER ? 'Engineering' : null,
        floor: user.role === Role.USER ? '3' : null,
        building: user.role === Role.USER ? 'Block A' : null,
        preferences: {
          dietary: user.role === Role.GUEST ? 'NONE' : 'VEG',
          notifications: { order: true, promo: user.role !== Role.GUEST },
          language: 'en',
        },
      },
      create: {
        user_id: user.id,
        full_name: user.full_name,
        employee_id: user.employee_id,
        department: user.role === Role.USER ? 'Engineering' : null,
        floor: user.role === Role.USER ? '3' : null,
        building: user.role === Role.USER ? 'Block A' : null,
        preferences: {
          dietary: user.role === Role.GUEST ? 'NONE' : 'VEG',
          notifications: { order: true, promo: user.role !== Role.GUEST },
          language: 'en',
        },
      },
    });
  }

  const vendorInfosys = usersByPhone.get('+919999900006');
  const vendorWipro = usersByPhone.get('+919999900008');
  if (!vendorInfosys || !vendorWipro) {
    throw new Error('Vendor users are required but were not seeded.');
  }

  await prisma.vendorProfile.upsert({
    where: { user_id: vendorInfosys.id },
    update: {
      business_name: 'Infosys Food Court Partner',
      business_address: 'Electronic City Campus Gate 2',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560100',
      gstin: '29ABCDE1234F1Z5',
      fssai_number: '12345678901234',
      bank_name: 'HDFC Bank',
      account_number: '111122223333',
      ifsc_code: 'HDFC0001234',
      is_verified: true,
    },
    create: {
      user_id: vendorInfosys.id,
      business_name: 'Infosys Food Court Partner',
      business_address: 'Electronic City Campus Gate 2',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560100',
      gstin: '29ABCDE1234F1Z5',
      fssai_number: '12345678901234',
      bank_name: 'HDFC Bank',
      account_number: '111122223333',
      ifsc_code: 'HDFC0001234',
      is_verified: true,
    },
  });

  await prisma.vendorProfile.upsert({
    where: { user_id: vendorWipro.id },
    update: {
      business_name: 'Wipro Canteen Vendor',
      business_address: 'Wipro Campus, Whitefield',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560066',
      gstin: '29ABCDE1234F1Z6',
      fssai_number: '22345678901234',
      bank_name: 'ICICI Bank',
      account_number: '444455556666',
      ifsc_code: 'ICIC0005678',
      is_verified: true,
    },
    create: {
      user_id: vendorWipro.id,
      business_name: 'Wipro Canteen Vendor',
      business_address: 'Wipro Campus, Whitefield',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560066',
      gstin: '29ABCDE1234F1Z6',
      fssai_number: '22345678901234',
      bank_name: 'ICICI Bank',
      account_number: '444455556666',
      ifsc_code: 'ICIC0005678',
      is_verified: true,
    },
  });

  const opsAdmin = usersByPhone.get('+919999900002');
  if (!opsAdmin) {
    throw new Error('Ops admin user is required but was not seeded.');
  }

  const rosterTenants = [infosys, wipro, capgemini, novanest, zenmatrix];
  for (const tenant of rosterTenants) {
    for (let i = 1; i <= 10; i += 1) {
      const employee_id = `${tenant.domain.split('.')[0].toUpperCase().slice(0, 3)}-EMP-${String(i).padStart(3, '0')}`;
      const email = `emp${String(i).padStart(3, '0')}@${tenant.domain}`;
      await prisma.employeeRoster.upsert({
        where: { tenant_id_employee_id: { tenant_id: tenant.id, employee_id } },
        update: {
          email,
          full_name: `${tenant.name} Employee ${String(i).padStart(3, '0')}`,
          department: i % 2 === 0 ? 'Operations' : 'Engineering',
          is_active: true,
          uploaded_by: opsAdmin.id,
        },
        create: {
          tenant_id: tenant.id,
          employee_id,
          email,
          full_name: `${tenant.name} Employee ${String(i).padStart(3, '0')}`,
          department: i % 2 === 0 ? 'Operations' : 'Engineering',
          is_active: true,
          uploaded_by: opsAdmin.id,
        },
      });
    }
  }

  // Ensure contract-referenced seeded users exist in roster.
  await prisma.employeeRoster.upsert({
    where: { tenant_id_employee_id: { tenant_id: infosys.id, employee_id: 'INF-EMP-001' } },
    update: { email: 'emp001@infosys.com', full_name: 'Infosys Employee 001', department: 'Engineering', is_active: true, uploaded_by: opsAdmin.id },
    create: {
      tenant_id: infosys.id,
      employee_id: 'INF-EMP-001',
      email: 'emp001@infosys.com',
      full_name: 'Infosys Employee 001',
      department: 'Engineering',
      is_active: true,
      uploaded_by: opsAdmin.id,
    },
  });

  await prisma.employeeRoster.upsert({
    where: { tenant_id_employee_id: { tenant_id: wipro.id, employee_id: 'WIP-EMP-001' } },
    update: { email: 'emp001@wipro.com', full_name: 'Wipro Employee 001', department: 'Engineering', is_active: true, uploaded_by: opsAdmin.id },
    create: {
      tenant_id: wipro.id,
      employee_id: 'WIP-EMP-001',
      email: 'emp001@wipro.com',
      full_name: 'Wipro Employee 001',
      department: 'Engineering',
      is_active: true,
      uploaded_by: opsAdmin.id,
    },
  });

  const allRoles: Role[] = [Role.SUPER_ADMIN, Role.TECH_ADMIN, Role.OPS_ADMIN, Role.VENDOR, Role.USER, Role.GUEST];
  const allModules: AppModule[] = [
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
  ];

  for (const role of allRoles) {
    for (const module of allModules) {
      const perms = buildPermissions(role, module);
      await prisma.rolePermission.upsert({
        where: { role_module: { role, module } },
        update: perms,
        create: { role, module, ...perms },
      });
    }
  }

  const superAdmin = usersByPhone.get('+919999900001');
  const techAdmin = usersByPhone.get('+919999900003');
  const infosysEmployee = usersByPhone.get('+919999900004');
  const guestUser = usersByPhone.get('+919999900005');
  if (!superAdmin || !techAdmin || !infosysEmployee || !guestUser) {
    throw new Error('Expected core users missing after seed.');
  }

  const auditSeed = [
    { id: 'seed-audit-1', user_id: superAdmin.id, tenant_id: infosys.id, action: AuditAction.ADMIN_LOGIN, module: AuditModule.AUTH, metadata: { source: 'seed' } },
    { id: 'seed-audit-2', user_id: infosysEmployee.id, tenant_id: infosys.id, action: AuditAction.USER_LOGIN, module: AuditModule.AUTH, metadata: { source: 'seed' } },
    { id: 'seed-audit-3', user_id: vendorInfosys.id, tenant_id: infosys.id, action: AuditAction.VENDOR_LOGIN, module: AuditModule.AUTH, metadata: { source: 'seed' } },
    { id: 'seed-audit-4', user_id: opsAdmin.id, tenant_id: infosys.id, action: AuditAction.BULK_EMPLOYEE_UPLOAD, module: AuditModule.EMPLOYEE, metadata: { source: 'seed', rows: 10 } },
    { id: 'seed-audit-5', user_id: guestUser.id, tenant_id: null, action: AuditAction.GUEST_REGISTER, module: AuditModule.AUTH, metadata: { source: 'seed' } },
  ];

  await prisma.auditLog.createMany({
    data: auditSeed.map((log) => ({
      id: log.id,
      user_id: log.user_id,
      tenant_id: log.tenant_id,
      action: log.action,
      module: log.module,
      ip_address: '127.0.0.1',
      device: 'seed-script',
      metadata: log.metadata,
    })),
    skipDuplicates: true,
  });

  await prisma.bulkUploadLog.upsert({
    where: { id: 'seed-bulk-upload-1' },
    update: {
      tenant_id: infosys.id,
      uploaded_by: opsAdmin.id,
      file_name: 'employee_roster_infosys_seed.csv',
      gcs_path: 'seed/employee_roster_infosys_seed.csv',
      total_records: 12,
      success_count: 12,
      failed_count: 0,
      status: UploadStatus.COMPLETED,
    },
    create: {
      id: 'seed-bulk-upload-1',
      tenant_id: infosys.id,
      uploaded_by: opsAdmin.id,
      file_name: 'employee_roster_infosys_seed.csv',
      gcs_path: 'seed/employee_roster_infosys_seed.csv',
      total_records: 12,
      success_count: 12,
      failed_count: 0,
      status: UploadStatus.COMPLETED,
    },
  });

  const now = Date.now();
  await prisma.session.deleteMany({ where: { refresh_token: { startsWith: 'seed-' } } });
  for (const user of usersByPhone.values()) {
    for (let i = 1; i <= 2; i += 1) {
      await prisma.session.create({
        data: {
          user_id: user.id,
          refresh_token: `seed-${user.id}-${i}-${now}`,
          device: i === 1 ? 'iPhone 15' : 'Pixel 8',
          ip_address: i === 1 ? '10.0.0.10' : '10.0.0.11',
          is_revoked: false,
          expires_at: new Date(now + 7 * 24 * 60 * 60 * 1000),
        },
      });
    }
  }

  await prisma.delegation.upsert({
    where: { id: 'seed-delegation-auth' },
    update: {
      is_active: true,
      starts_at: new Date(now),
      expires_at: new Date(now + 24 * 60 * 60 * 1000),
    },
    create: {
      id: 'seed-delegation-auth',
      delegator_id: superAdmin.id,
      delegatee_id: techAdmin.id,
      module: AppModule.AUTH,
      reason: 'Seeded temporary delegation',
      is_active: true,
      starts_at: new Date(now),
      expires_at: new Date(now + 24 * 60 * 60 * 1000),
    },
  });

  await prisma.contactChangeRequest.upsert({
    where: { id: 'seed-contact-change-1' },
    update: { status: ContactStatus.PENDING, otp_verified: false },
    create: {
      id: 'seed-contact-change-1',
      user_id: infosysEmployee.id,
      type: ContactType.EMAIL,
      old_value: 'emp001@infosys.com',
      new_value: 'emp001.new@infosys.com',
      otp_verified: false,
      status: ContactStatus.PENDING,
    },
  });

  await prisma.guestUpgradeRequest.upsert({
    where: { user_id: guestUser.id },
    update: {
      employee_id: 'INF-EMP-009',
      work_email: 'emp009@infosys.com',
      tenant_id: infosys.id,
      status: UpgradeStatus.PENDING,
    },
    create: {
      user_id: guestUser.id,
      employee_id: 'INF-EMP-009',
      work_email: 'emp009@infosys.com',
      tenant_id: infosys.id,
      status: UpgradeStatus.PENDING,
    },
  });

  // ─────────────────────────────────────────────────────────────────
  // MODULE 2 — DISC SEED DATA
  // ─────────────────────────────────────────────────────────────────

  const emp002Infosys  = usersByPhone.get('+919999900010')!;
  const emp001Capgemini = usersByPhone.get('+919999900011')!;
  const vendor013User  = usersByPhone.get('+919999900013')!;
  const vendor014User  = usersByPhone.get('+919999900014')!;

  // ── Update existing vendor profiles with Module 2 discovery fields ──
  await prisma.vendorProfile.update({
    where: { user_id: vendorInfosys.id },
    data: {
      cuisine: 'North Indian',
      description: 'Authentic North Indian meals — biryanis, curries, and fresh bread. Hot and served fast.',
      banner_url: 'https://placehold.co/800x300/FF6B35/white?text=Infosys+Food+Court',
      accepts_orders: true,
    },
  });

  await prisma.vendorProfile.update({
    where: { user_id: vendorWipro.id },
    data: {
      cuisine: 'South Indian',
      description: 'Traditional South Indian tiffin — idli, dosa, and filter coffee done right.',
      banner_url: 'https://placehold.co/800x300/2ECC71/white?text=Wipro+Canteen',
      accepts_orders: true,
    },
  });

  // ── New vendor profiles for Module 2 test users ──────────────────
  const vpGreenBites = await prisma.vendorProfile.upsert({
    where: { user_id: vendor013User.id },
    update: {
      business_name: 'Green Bites',
      cuisine: 'Multi-Cuisine',
      description: 'Healthy bowls, wraps, and power meals for the health-conscious professional.',
      banner_url: 'https://placehold.co/800x300/27AE60/white?text=Green+Bites',
      accepts_orders: true,
      is_verified: true,
    },
    create: {
      user_id: vendor013User.id,
      business_name: 'Green Bites',
      business_address: 'Infosys Electronic City, Block A',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560100',
      gstin: '29XYZAB1234F1Z7',
      fssai_number: '33345678901234',
      bank_name: 'SBI',
      account_number: '777788889999',
      ifsc_code: 'SBIN0001234',
      cuisine: 'Multi-Cuisine',
      description: 'Healthy bowls, wraps, and power meals for the health-conscious professional.',
      banner_url: 'https://placehold.co/800x300/27AE60/white?text=Green+Bites',
      accepts_orders: true,
      is_verified: true,
    },
  });

  const vpSpiceRoute = await prisma.vendorProfile.upsert({
    where: { user_id: vendor014User.id },
    update: {
      business_name: 'Spice Route',
      cuisine: 'Chinese',
      description: 'Indo-Chinese fusion — noodles, fried rice, and chilli dishes.',
      banner_url: 'https://placehold.co/800x300/E74C3C/white?text=Spice+Route',
      accepts_orders: true,
      is_verified: true,
    },
    create: {
      user_id: vendor014User.id,
      business_name: 'Spice Route',
      business_address: 'Capgemini Manyata Tech Park',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560045',
      gstin: '29XYZCD5678F1Z8',
      fssai_number: '44445678901234',
      bank_name: 'Axis Bank',
      account_number: '101010202020',
      ifsc_code: 'UTIB0001234',
      cuisine: 'Chinese',
      description: 'Indo-Chinese fusion — noodles, fried rice, and chilli dishes.',
      banner_url: 'https://placehold.co/800x300/E74C3C/white?text=Spice+Route',
      accepts_orders: true,
      is_verified: true,
    },
  });

  // Fetch existing vendor profile IDs
  const vpInfosys = await prisma.vendorProfile.findUniqueOrThrow({ where: { user_id: vendorInfosys.id } });
  const vpWipro   = await prisma.vendorProfile.findUniqueOrThrow({ where: { user_id: vendorWipro.id } });

  // ── TenantSites ──────────────────────────────────────────────────
  const infosysEC_A = await prisma.tenantSite.upsert({
    where: { tenant_id_name: { tenant_id: infosys.id, name: 'EC Block A - Ground Floor' } },
    update: { city: 'Bengaluru', building: 'Block A', floor: 'Ground Floor', display_order: 1 },
    create: { tenant_id: infosys.id, name: 'EC Block A - Ground Floor', city: 'Bengaluru', building: 'Block A', floor: 'Ground Floor', display_order: 1 },
  });

  const infosysEC_B = await prisma.tenantSite.upsert({
    where: { tenant_id_name: { tenant_id: infosys.id, name: 'EC Block A - 1st Floor' } },
    update: { city: 'Bengaluru', building: 'Block A', floor: '1st Floor', display_order: 2 },
    create: { tenant_id: infosys.id, name: 'EC Block A - 1st Floor', city: 'Bengaluru', building: 'Block A', floor: '1st Floor', display_order: 2 },
  });

  const capgeminiB1 = await prisma.tenantSite.upsert({
    where: { tenant_id_name: { tenant_id: capgemini.id, name: 'Manyata B1 Cafeteria' } },
    update: { city: 'Bengaluru', building: 'B1', floor: 'Ground Floor', display_order: 1 },
    create: { tenant_id: capgemini.id, name: 'Manyata B1 Cafeteria', city: 'Bengaluru', building: 'B1', floor: 'Ground Floor', display_order: 1 },
  });

  const capgeminiB2 = await prisma.tenantSite.upsert({
    where: { tenant_id_name: { tenant_id: capgemini.id, name: 'Manyata B2 Cafeteria' } },
    update: { city: 'Bengaluru', building: 'B2', floor: 'Ground Floor', display_order: 2 },
    create: { tenant_id: capgemini.id, name: 'Manyata B2 Cafeteria', city: 'Bengaluru', building: 'B2', floor: 'Ground Floor', display_order: 2 },
  });

  const novanestHSR = await prisma.tenantSite.upsert({
    where: { tenant_id_name: { tenant_id: novanest.id, name: 'HSR Main Cafeteria' } },
    update: { city: 'Bengaluru', building: 'Main Block', floor: 'Ground Floor', display_order: 1 },
    create: { tenant_id: novanest.id, name: 'HSR Main Cafeteria', city: 'Bengaluru', building: 'Main Block', floor: 'Ground Floor', display_order: 1 },
  });

  const wiproMain = await prisma.tenantSite.upsert({
    where: { tenant_id_name: { tenant_id: wipro.id, name: 'Whitefield Main Cafeteria' } },
    update: { city: 'Bengaluru', building: 'Tower A', floor: 'Ground Floor', display_order: 1 },
    create: { tenant_id: wipro.id, name: 'Whitefield Main Cafeteria', city: 'Bengaluru', building: 'Tower A', floor: 'Ground Floor', display_order: 1 },
  });

  const zenmatrixFoodCourt = await prisma.tenantSite.upsert({
    where: { tenant_id_name: { tenant_id: zenmatrix.id, name: 'Orbit Tech Park — Food Court' } },
    update: { city: 'Bengaluru', building: 'Block O', floor: 'Ground Floor', display_order: 1 },
    create: { tenant_id: zenmatrix.id, name: 'Orbit Tech Park — Food Court', city: 'Bengaluru', building: 'Block O', floor: 'Ground Floor', display_order: 1 },
  });

  // ── VendorSchedules (times in UTC = IST − 5:30) ──────────────────
  // 09:00 IST = 03:30 UTC | 16:00 IST = 10:30 UTC | Sunday = closed
  for (const vp of [vpInfosys, vpGreenBites, vpWipro, vpSpiceRoute]) {
    for (let day = 0; day <= 6; day++) {
      await prisma.vendorSchedule.upsert({
        where: { vendor_id_day_of_week: { vendor_id: vp.id, day_of_week: day } },
        update: { open_time: '03:30', close_time: '10:30', is_closed: day === 6 },
        create: { vendor_id: vp.id, day_of_week: day, open_time: '03:30', close_time: '10:30', is_closed: day === 6 },
      });
    }
  }

  // ── TenantVendorMappings ─────────────────────────────────────────
  // VendorProfiles are global; each tenant site gets a realistic subset so demo data
  // does not show the same stall (e.g. Spice Route) at every company unless mapped.
  const allVendorIds = [vpInfosys.id, vpWipro.id, vpGreenBites.id, vpSpiceRoute.id];

  const vendorIdsForTenant = (label: string): string[] => {
    switch (label) {
      case 'infosys':
        return [vpInfosys.id, vpWipro.id, vpGreenBites.id];
      case 'wipro':
        return [vpWipro.id, vpInfosys.id, vpGreenBites.id];
      case 'capgemini':
        return [...allVendorIds];
      case 'novanest':
        return [vpInfosys.id, vpWipro.id, vpGreenBites.id];
      case 'zenmatrix':
        return [vpWipro.id, vpGreenBites.id, vpSpiceRoute.id];
      default:
        return allVendorIds;
    }
  };

  const tenantSitePairs: { tenant_id: string; site_id: string; tenantLabel: string }[] = [
    { tenant_id: infosys.id, site_id: infosysEC_A.id, tenantLabel: 'infosys' },
    { tenant_id: infosys.id, site_id: infosysEC_B.id, tenantLabel: 'infosys' },
    { tenant_id: wipro.id, site_id: wiproMain.id, tenantLabel: 'wipro' },
    { tenant_id: capgemini.id, site_id: capgeminiB1.id, tenantLabel: 'capgemini' },
    { tenant_id: capgemini.id, site_id: capgeminiB2.id, tenantLabel: 'capgemini' },
    { tenant_id: novanest.id, site_id: novanestHSR.id, tenantLabel: 'novanest' },
    { tenant_id: zenmatrix.id, site_id: zenmatrixFoodCourt.id, tenantLabel: 'zenmatrix' },
  ];

  await prisma.$transaction(
    tenantSitePairs.flatMap(({ tenant_id, site_id, tenantLabel }) =>
      vendorIdsForTenant(tenantLabel).map((vendor_id, idx) =>
        prisma.tenantVendorMapping.upsert({
          where: {
            tenant_id_site_id_vendor_id: { tenant_id, site_id, vendor_id },
          },
          update: {
            is_featured: idx === 0,
            is_visible: true,
            display_order: idx + 1,
          },
          create: {
            tenant_id,
            site_id,
            vendor_id,
            is_featured: idx === 0,
            is_visible: true,
            display_order: idx + 1,
            created_by_admin: superAdmin!.id,
          },
        }),
      ),
    ),
  );

  // ── MenuCategories ───────────────────────────────────────────────
  const catMain = await prisma.menuCategory.upsert({
    where: { vendor_id_name: { vendor_id: vpInfosys.id, name: 'Main Course' } },
    update: { display_order: 1 }, create: { vendor_id: vpInfosys.id, name: 'Main Course', display_order: 1 },
  });
  const catSnacks = await prisma.menuCategory.upsert({
    where: { vendor_id_name: { vendor_id: vpInfosys.id, name: 'Snacks' } },
    update: { display_order: 2 }, create: { vendor_id: vpInfosys.id, name: 'Snacks', display_order: 2 },
  });
  const catBeverages = await prisma.menuCategory.upsert({
    where: { vendor_id_name: { vendor_id: vpInfosys.id, name: 'Beverages' } },
    update: { display_order: 3 }, create: { vendor_id: vpInfosys.id, name: 'Beverages', display_order: 3 },
  });
  const catBowls = await prisma.menuCategory.upsert({
    where: { vendor_id_name: { vendor_id: vpGreenBites.id, name: 'Healthy Bowls' } },
    update: { display_order: 1 }, create: { vendor_id: vpGreenBites.id, name: 'Healthy Bowls', display_order: 1 },
  });
  const catWraps = await prisma.menuCategory.upsert({
    where: { vendor_id_name: { vendor_id: vpGreenBites.id, name: 'Wraps & Rolls' } },
    update: { display_order: 2 }, create: { vendor_id: vpGreenBites.id, name: 'Wraps & Rolls', display_order: 2 },
  });
  const catWiproTiffin = await prisma.menuCategory.upsert({
    where: { vendor_id_name: { vendor_id: vpWipro.id, name: 'South Indian Tiffin' } },
    update: { display_order: 1 },
    create: { vendor_id: vpWipro.id, name: 'South Indian Tiffin', display_order: 1 },
  });
  const catSpiceWok = await prisma.menuCategory.upsert({
    where: { vendor_id_name: { vendor_id: vpSpiceRoute.id, name: 'Wok & Rice' } },
    update: { display_order: 1 },
    create: { vendor_id: vpSpiceRoute.id, name: 'Wok & Rice', display_order: 1 },
  });

  // ── MenuItems ────────────────────────────────────────────────────
  const itemBiryani = await prisma.menuItem.upsert({
    where: { id: 'seed-item-biryani' },
    update: { name: 'Chicken Biryani', base_price: new Prisma.Decimal('120.00'), food_type: FoodType.NON_VEG, description: 'Hyderabadi style dum biryani with raita', attributes: { calories_kcal: 580, protein_g: 32, spice_level: 2, is_healthy: false }, is_available: true, display_order: 1 },
    create: { id: 'seed-item-biryani', vendor_id: vpInfosys.id, category_id: catMain.id, name: 'Chicken Biryani', base_price: new Prisma.Decimal('120.00'), food_type: FoodType.NON_VEG, description: 'Hyderabadi style dum biryani with raita', attributes: { calories_kcal: 580, protein_g: 32, spice_level: 2, is_healthy: false }, display_order: 1 },
  });
  const itemPaneer = await prisma.menuItem.upsert({
    where: { id: 'seed-item-paneer' },
    update: { name: 'Paneer Butter Masala', base_price: new Prisma.Decimal('90.00'), food_type: FoodType.VEG, description: 'Creamy tomato-based curry with soft paneer', attributes: { calories_kcal: 420, protein_g: 14, spice_level: 1, is_healthy: false }, is_available: true, display_order: 2 },
    create: { id: 'seed-item-paneer', vendor_id: vpInfosys.id, category_id: catMain.id, name: 'Paneer Butter Masala', base_price: new Prisma.Decimal('90.00'), food_type: FoodType.VEG, description: 'Creamy tomato-based curry with soft paneer', attributes: { calories_kcal: 420, protein_g: 14, spice_level: 1, is_healthy: false }, display_order: 2 },
  });
  const itemDal = await prisma.menuItem.upsert({
    where: { id: 'seed-item-dal' },
    update: { name: 'Dal Makhani + Rice', base_price: new Prisma.Decimal('80.00'), food_type: FoodType.VEG, description: 'Slow-cooked black lentils in a rich buttery gravy with steamed rice', attributes: { calories_kcal: 520, protein_g: 18, spice_level: 1, is_healthy: true }, is_available: true, display_order: 3 },
    create: { id: 'seed-item-dal', vendor_id: vpInfosys.id, category_id: catMain.id, name: 'Dal Makhani + Rice', base_price: new Prisma.Decimal('80.00'), food_type: FoodType.VEG, description: 'Slow-cooked black lentils in a rich buttery gravy with steamed rice', attributes: { calories_kcal: 520, protein_g: 18, spice_level: 1, is_healthy: true }, display_order: 3 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-samosa' },
    update: { name: 'Samosa (2 pcs)', base_price: new Prisma.Decimal('25.00'), food_type: FoodType.VEG, description: 'Crispy potato-filled samosas with green chutney', attributes: { calories_kcal: 180, spice_level: 1, is_healthy: false }, is_available: true, display_order: 1 },
    create: { id: 'seed-item-samosa', vendor_id: vpInfosys.id, category_id: catSnacks.id, name: 'Samosa (2 pcs)', base_price: new Prisma.Decimal('25.00'), food_type: FoodType.VEG, description: 'Crispy potato-filled samosas with green chutney', attributes: { calories_kcal: 180, spice_level: 1, is_healthy: false }, display_order: 1 },
  });
  const itemPuff = await prisma.menuItem.upsert({
    where: { id: 'seed-item-puff' },
    update: { name: 'Veg Puff', base_price: new Prisma.Decimal('20.00'), food_type: FoodType.VEG, description: 'Flaky pastry filled with spiced mixed vegetables', attributes: { calories_kcal: 210, spice_level: 1, is_healthy: false }, is_available: false, display_order: 2 },
    create: { id: 'seed-item-puff', vendor_id: vpInfosys.id, category_id: catSnacks.id, name: 'Veg Puff', base_price: new Prisma.Decimal('20.00'), food_type: FoodType.VEG, description: 'Flaky pastry filled with spiced mixed vegetables', attributes: { calories_kcal: 210, spice_level: 1, is_healthy: false }, is_available: false, display_order: 2 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-chai' },
    update: { name: 'Masala Chai', base_price: new Prisma.Decimal('15.00'), food_type: FoodType.VEG, description: 'Freshly brewed spiced tea with ginger and cardamom', attributes: { calories_kcal: 80, is_healthy: false }, is_available: true, display_order: 1 },
    create: { id: 'seed-item-chai', vendor_id: vpInfosys.id, category_id: catBeverages.id, name: 'Masala Chai', base_price: new Prisma.Decimal('15.00'), food_type: FoodType.VEG, description: 'Freshly brewed spiced tea with ginger and cardamom', attributes: { calories_kcal: 80, is_healthy: false }, display_order: 1 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-coldcoffee' },
    update: { name: 'Cold Coffee', base_price: new Prisma.Decimal('40.00'), food_type: FoodType.VEG, description: 'Chilled blended coffee with milk and ice cream', attributes: { calories_kcal: 220, is_healthy: false }, is_available: true, display_order: 2 },
    create: { id: 'seed-item-coldcoffee', vendor_id: vpInfosys.id, category_id: catBeverages.id, name: 'Cold Coffee', base_price: new Prisma.Decimal('40.00'), food_type: FoodType.VEG, description: 'Chilled blended coffee with milk and ice cream', attributes: { calories_kcal: 220, is_healthy: false }, display_order: 2 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-quinoa' },
    update: { name: 'Quinoa Veggie Bowl', base_price: new Prisma.Decimal('110.00'), food_type: FoodType.VEGAN, description: 'Protein-rich quinoa with roasted veggies, hummus and seeds', attributes: { calories_kcal: 390, protein_g: 14, is_healthy: true, spice_level: 0 }, is_available: true, display_order: 1 },
    create: { id: 'seed-item-quinoa', vendor_id: vpGreenBites.id, category_id: catBowls.id, name: 'Quinoa Veggie Bowl', base_price: new Prisma.Decimal('110.00'), food_type: FoodType.VEGAN, description: 'Protein-rich quinoa with roasted veggies, hummus and seeds', attributes: { calories_kcal: 390, protein_g: 14, is_healthy: true, spice_level: 0 }, display_order: 1 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-chicken-bowl' },
    update: { name: 'Grilled Chicken Bowl', base_price: new Prisma.Decimal('130.00'), food_type: FoodType.NON_VEG, description: 'Grilled chicken breast with brown rice, greens and peri-peri sauce', attributes: { calories_kcal: 480, protein_g: 38, is_healthy: true, spice_level: 1 }, is_available: true, display_order: 2 },
    create: { id: 'seed-item-chicken-bowl', vendor_id: vpGreenBites.id, category_id: catBowls.id, name: 'Grilled Chicken Bowl', base_price: new Prisma.Decimal('130.00'), food_type: FoodType.NON_VEG, description: 'Grilled chicken breast with brown rice, greens and peri-peri sauce', attributes: { calories_kcal: 480, protein_g: 38, is_healthy: true, spice_level: 1 }, display_order: 2 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-paneer-wrap' },
    update: { name: 'Paneer Tikka Wrap', base_price: new Prisma.Decimal('65.00'), food_type: FoodType.VEG, description: 'Chargrilled paneer tikka with mint chutney in a whole wheat wrap', attributes: { calories_kcal: 310, protein_g: 16, is_healthy: true, spice_level: 1 }, is_available: true, display_order: 1 },
    create: { id: 'seed-item-paneer-wrap', vendor_id: vpGreenBites.id, category_id: catWraps.id, name: 'Paneer Tikka Wrap', base_price: new Prisma.Decimal('65.00'), food_type: FoodType.VEG, description: 'Chargrilled paneer tikka with mint chutney in a whole wheat wrap', attributes: { calories_kcal: 310, protein_g: 16, is_healthy: true, spice_level: 1 }, display_order: 1 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-egg-roll' },
    update: { name: 'Egg Bhurji Roll', base_price: new Prisma.Decimal('55.00'), food_type: FoodType.NON_VEG, description: 'Spiced scrambled eggs with onion, capsicum in a soft paratha roll', attributes: { calories_kcal: 350, protein_g: 18, is_healthy: false, spice_level: 2 }, is_available: true, display_order: 2 },
    create: { id: 'seed-item-egg-roll', vendor_id: vpGreenBites.id, category_id: catWraps.id, name: 'Egg Bhurji Roll', base_price: new Prisma.Decimal('55.00'), food_type: FoodType.NON_VEG, description: 'Spiced scrambled eggs with onion, capsicum in a soft paratha roll', attributes: { calories_kcal: 350, protein_g: 18, is_healthy: false, spice_level: 2 }, display_order: 2 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-wipro-idli' },
    update: { name: 'Idli Sambar (3 pcs)', base_price: new Prisma.Decimal('45.00'), food_type: FoodType.VEG, description: 'Soft idlis with piping hot sambar and coconut chutney', attributes: { calories_kcal: 280, protein_g: 9, is_healthy: true, spice_level: 1 }, is_available: true, display_order: 1 },
    create: { id: 'seed-item-wipro-idli', vendor_id: vpWipro.id, category_id: catWiproTiffin.id, name: 'Idli Sambar (3 pcs)', base_price: new Prisma.Decimal('45.00'), food_type: FoodType.VEG, description: 'Soft idlis with piping hot sambar and coconut chutney', attributes: { calories_kcal: 280, protein_g: 9, is_healthy: true, spice_level: 1 }, display_order: 1 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-wipro-dosa' },
    update: { name: 'Masala Dosa', base_price: new Prisma.Decimal('65.00'), food_type: FoodType.VEG, description: 'Crisp dosa with spiced potato filling', attributes: { calories_kcal: 420, protein_g: 10, is_healthy: false, spice_level: 2 }, is_available: true, display_order: 2 },
    create: { id: 'seed-item-wipro-dosa', vendor_id: vpWipro.id, category_id: catWiproTiffin.id, name: 'Masala Dosa', base_price: new Prisma.Decimal('65.00'), food_type: FoodType.VEG, description: 'Crisp dosa with spiced potato filling', attributes: { calories_kcal: 420, protein_g: 10, is_healthy: false, spice_level: 2 }, display_order: 2 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-spice-padthai' },
    update: { name: 'Vegetable Pad Thai', base_price: new Prisma.Decimal('120.00'), food_type: FoodType.VEG, description: 'Stir-fried rice noodles with tamarind, peanuts and lime', attributes: { calories_kcal: 510, protein_g: 12, is_healthy: false, spice_level: 2 }, is_available: true, display_order: 1 },
    create: { id: 'seed-item-spice-padthai', vendor_id: vpSpiceRoute.id, category_id: catSpiceWok.id, name: 'Vegetable Pad Thai', base_price: new Prisma.Decimal('120.00'), food_type: FoodType.VEG, description: 'Stir-fried rice noodles with tamarind, peanuts and lime', attributes: { calories_kcal: 510, protein_g: 12, is_healthy: false, spice_level: 2 }, display_order: 1 },
  });
  await prisma.menuItem.upsert({
    where: { id: 'seed-item-spice-friedrice' },
    update: { name: 'Chicken Fried Rice', base_price: new Prisma.Decimal('135.00'), food_type: FoodType.NON_VEG, description: 'Wok-tossed rice with tender chicken and spring onion', attributes: { calories_kcal: 560, protein_g: 28, is_healthy: false, spice_level: 2 }, is_available: true, display_order: 2 },
    create: { id: 'seed-item-spice-friedrice', vendor_id: vpSpiceRoute.id, category_id: catSpiceWok.id, name: 'Chicken Fried Rice', base_price: new Prisma.Decimal('135.00'), food_type: FoodType.NON_VEG, description: 'Wok-tossed rice with tender chicken and spring onion', attributes: { calories_kcal: 560, protein_g: 28, is_healthy: false, spice_level: 2 }, display_order: 2 },
  });

  // ── ItemVariants ─────────────────────────────────────────────────
  await prisma.itemVariant.upsert({ where: { id: 'seed-variant-biryani-half' }, update: { name: 'Half', price_delta: new Prisma.Decimal('-20.00') }, create: { id: 'seed-variant-biryani-half', item_id: itemBiryani.id, name: 'Half', price_delta: new Prisma.Decimal('-20.00') } });
  await prisma.itemVariant.upsert({ where: { id: 'seed-variant-biryani-full' }, update: { name: 'Full', price_delta: new Prisma.Decimal('0.00') },   create: { id: 'seed-variant-biryani-full', item_id: itemBiryani.id, name: 'Full', price_delta: new Prisma.Decimal('0.00') } });
  await prisma.itemVariant.upsert({ where: { id: 'seed-variant-dal-regular' }, update: { name: 'Regular', price_delta: new Prisma.Decimal('0.00') }, create: { id: 'seed-variant-dal-regular', item_id: itemDal.id, name: 'Regular', price_delta: new Prisma.Decimal('0.00') } });
  await prisma.itemVariant.upsert({ where: { id: 'seed-variant-dal-large' },   update: { name: 'Large', price_delta: new Prisma.Decimal('20.00') },  create: { id: 'seed-variant-dal-large', item_id: itemDal.id, name: 'Large', price_delta: new Prisma.Decimal('20.00') } });
  await prisma.itemVariant.upsert({ where: { id: 'seed-variant-paneer-half' }, update: { name: 'Half', price_delta: new Prisma.Decimal('-15.00') }, create: { id: 'seed-variant-paneer-half', item_id: itemPaneer.id, name: 'Half', price_delta: new Prisma.Decimal('-15.00') } });
  await prisma.itemVariant.upsert({ where: { id: 'seed-variant-paneer-full' }, update: { name: 'Full', price_delta: new Prisma.Decimal('0.00') },   create: { id: 'seed-variant-paneer-full', item_id: itemPaneer.id, name: 'Full', price_delta: new Prisma.Decimal('0.00') } });

  // ── ItemAddons ───────────────────────────────────────────────────
  await prisma.itemAddon.upsert({ where: { id: 'seed-addon-biryani-raita' }, update: { name: 'Extra Raita', price: new Prisma.Decimal('15.00') }, create: { id: 'seed-addon-biryani-raita', item_id: itemBiryani.id, name: 'Extra Raita', price: new Prisma.Decimal('15.00') } });
  await prisma.itemAddon.upsert({ where: { id: 'seed-addon-biryani-salad' }, update: { name: 'Extra Salad', price: new Prisma.Decimal('10.00') }, create: { id: 'seed-addon-biryani-salad', item_id: itemBiryani.id, name: 'Extra Salad', price: new Prisma.Decimal('10.00') } });
  await prisma.itemAddon.upsert({ where: { id: 'seed-addon-dal-papad' },     update: { name: 'Papad',       price: new Prisma.Decimal('5.00') },  create: { id: 'seed-addon-dal-papad', item_id: itemDal.id, name: 'Papad', price: new Prisma.Decimal('5.00') } });

  // ── MenuConstraints (per-tenant overrides) ───────────────────────
  // Hide Chicken Biryani for Capgemini (non-veg policy)
  await prisma.menuConstraint.upsert({
    where: { tenant_id_vendor_id_item_id: { tenant_id: capgemini.id, vendor_id: vpInfosys.id, item_id: itemBiryani.id } },
    update: { is_visible: false, force_oos: false },
    create: { tenant_id: capgemini.id, vendor_id: vpInfosys.id, item_id: itemBiryani.id, is_visible: false, force_oos: false, created_by: superAdmin!.id },
  });
  // Force Veg Puff OOS for NovaNest
  await prisma.menuConstraint.upsert({
    where: { tenant_id_vendor_id_item_id: { tenant_id: novanest.id, vendor_id: vpInfosys.id, item_id: itemPuff.id } },
    update: { is_visible: true, force_oos: true },
    create: { tenant_id: novanest.id, vendor_id: vpInfosys.id, item_id: itemPuff.id, is_visible: true, force_oos: true, created_by: opsAdmin!.id },
  });

  // ── Promotions ───────────────────────────────────────────────────
  await prisma.promotion.upsert({
    where: { id: 'seed-promo-infosys-lunch' },
    update: { title: 'Lunch Special — 15% Off All Mains', is_active: true },
    create: {
      id: 'seed-promo-infosys-lunch',
      tenant_id: infosys.id,
      site_id: null,
      title: 'Lunch Special — 15% Off All Mains',
      image_url: 'https://placehold.co/800x300/FF6B35/white?text=Lunch+Special',
      cta_text: 'Order Now',
      target_type: PromotionTargetType.VENDOR,
      is_active: true,
      start_at: new Date('2026-01-01'),
      end_at: new Date('2026-12-31'),
      display_order: 1,
      created_by: superAdmin!.id,
    },
  });

  await prisma.promotion.upsert({
    where: { id: 'seed-promo-cap-greenbites' },
    update: { title: 'New Vendor Alert! Green Bites is here', is_active: true },
    create: {
      id: 'seed-promo-cap-greenbites',
      tenant_id: capgemini.id,
      site_id: capgeminiB2.id,
      title: 'New Vendor Alert! Green Bites is here',
      image_url: 'https://placehold.co/800x300/27AE60/white?text=Green+Bites+is+Here',
      cta_text: 'Explore Menu',
      target_type: PromotionTargetType.VENDOR,
      target_id: vpGreenBites.id,
      is_active: true,
      start_at: new Date('2026-04-01'),
      end_at: new Date('2026-12-31'),
      display_order: 1,
      created_by: superAdmin!.id,
    },
  });

  // ── VendorRatings (DB trigger auto-updates avg_rating) ───────────
  const infosysEmp = usersByPhone.get('+919999900004')!;
  const wiproEmp   = usersByPhone.get('+919999900007')!;

  await prisma.vendorRating.upsert({
    where: { user_id_order_id: { user_id: infosysEmp.id, order_id: 'seed-order-001' } },
    update: { rating: 4, review: 'Great food and fast service. Biryani was excellent!', is_hidden: false },
    create: { user_id: infosysEmp.id, vendor_id: vpInfosys.id, order_id: 'seed-order-001', rating: 4, review: 'Great food and fast service. Biryani was excellent!' },
  });
  await prisma.vendorRating.upsert({
    where: { user_id_order_id: { user_id: emp002Infosys.id, order_id: 'seed-order-002' } },
    update: { rating: 3, review: 'Average. Could use more variety.', is_hidden: false },
    create: { user_id: emp002Infosys.id, vendor_id: vpInfosys.id, order_id: 'seed-order-002', rating: 3, review: 'Average. Could use more variety.' },
  });
  await prisma.vendorRating.upsert({
    where: { user_id_order_id: { user_id: wiproEmp.id, order_id: 'seed-order-003' } },
    update: { rating: 5, review: 'Absolutely loved the Quinoa Bowl. Very healthy!', is_hidden: false },
    create: { user_id: wiproEmp.id, vendor_id: vpGreenBites.id, order_id: 'seed-order-003', rating: 5, review: 'Absolutely loved the Quinoa Bowl. Very healthy!' },
  });
  await prisma.vendorRating.upsert({
    where: { user_id_order_id: { user_id: emp001Capgemini.id, order_id: 'seed-order-004' } },
    update: { rating: 5, review: 'Paneer Tikka Wrap is amazing. My go-to lunch!', is_hidden: false },
    create: { user_id: emp001Capgemini.id, vendor_id: vpGreenBites.id, order_id: 'seed-order-004', rating: 5, review: 'Paneer Tikka Wrap is amazing. My go-to lunch!' },
  });

  // ── UserFavourites ───────────────────────────────────────────────
  await prisma.userFavourite.upsert({ where: { user_id_vendor_id: { user_id: infosysEmp.id,    vendor_id: vpInfosys.id    } }, update: {}, create: { user_id: infosysEmp.id,    vendor_id: vpInfosys.id    } });
  await prisma.userFavourite.upsert({ where: { user_id_vendor_id: { user_id: infosysEmp.id,    vendor_id: vpGreenBites.id } }, update: {}, create: { user_id: infosysEmp.id,    vendor_id: vpGreenBites.id } });
  await prisma.userFavourite.upsert({ where: { user_id_vendor_id: { user_id: emp002Infosys.id, vendor_id: vpGreenBites.id } }, update: {}, create: { user_id: emp002Infosys.id, vendor_id: vpGreenBites.id } });
  await prisma.userFavourite.upsert({ where: { user_id_vendor_id: { user_id: emp001Capgemini.id, vendor_id: vpGreenBites.id } }, update: {}, create: { user_id: emp001Capgemini.id, vendor_id: vpGreenBites.id } });

  // ── Set default_site_id for emp002 (user who already knows their floor) ──
  await prisma.user.update({
    where: { id: emp002Infosys.id },
    data: { default_site_id: infosysEC_A.id, default_vendor_id: vpInfosys.id },
  });

  console.log('Seed complete: tenants, settings, users, profiles, roster, RBAC, audit logs, sessions.');
}

main()
  .catch((error) => {
    console.error('Seed failed:', error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
