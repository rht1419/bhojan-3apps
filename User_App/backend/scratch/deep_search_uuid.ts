import { PrismaClient } from '@prisma/client';
const prisma = new PrismaClient();

async function main() {
  const uuid = '17fa9e6b-622d-4537-a725-2ae93409089c';
  console.log('Searching for UUID:', uuid);

  // Search User
  const u = await prisma.user.findUnique({ where: { id: uuid } });
  if (u) console.log('Found in User:', u.full_name, u.email);

  // Search Tenant
  const t = await prisma.tenant.findUnique({ where: { id: uuid } });
  if (t) console.log('Found in Tenant:', t.name);

  // Search VendorProfile
  const vp = await prisma.vendorProfile.findFirst({ where: { OR: [{ id: uuid }, { user_id: uuid }] } });
  if (vp) console.log('Found in VendorProfile:', vp.business_name);

  // Search TenantSite
  const ts = await prisma.tenantSite.findUnique({ where: { id: uuid } });
  if (ts) console.log('Found in TenantSite:', ts.name);

  // Search MenuItem
  const mi = await prisma.menuItem.findUnique({ where: { id: uuid } });
  if (mi) console.log('Found in MenuItem:', mi.name);

  // Search MenuCategory
  const mc = await prisma.menuCategory.findUnique({ where: { id: uuid } });
  if (mc) console.log('Found in MenuCategory:', mc.name);
  
  if (!u && !t && !vp && !ts && !mi && !mc) {
      console.log('UUID not found in primary tables.');
  }
}

main().catch(console.error).finally(() => prisma.$disconnect());
