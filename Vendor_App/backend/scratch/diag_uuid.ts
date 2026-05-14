import { PrismaClient } from '@prisma/client';
const prisma = new PrismaClient();

async function main() {
  const uuid = '17fa9e6b-622d-4537-a725-2ae93409089c';
  console.log('--- DIAGNOSTIC FOR UUID:', uuid, '---');

  const vendor = await prisma.vendorProfile.findFirst({
    where: { OR: [{ id: uuid }, { user_id: uuid }] },
  });
  console.log('Vendor Profile:', vendor ? `Found: ${vendor.business_name} (ID: ${vendor.id})` : 'NOT FOUND');

  const tenant = await prisma.tenant.findUnique({ where: { id: uuid } });
  console.log('Tenant:', tenant ? `Found: ${tenant.name} (ID: ${tenant.id})` : 'NOT FOUND');

  const user = await prisma.user.findUnique({ where: { id: uuid } });
  console.log('User:', user ? `Found: ${user.full_name} (Role: ${user.role})` : 'NOT FOUND');

  if (vendor) {
    const mappings = await prisma.tenantVendorMapping.findMany({
      where: { vendor_id: vendor.id },
      include: { tenant: true }
    });
    console.log('Mappings found:', mappings.length);
    mappings.forEach(m => console.log(`- Mapped to Tenant: ${m.tenant.name} (${m.tenant.id})`));
  }
}

main().catch(console.error).finally(() => prisma.$disconnect());
