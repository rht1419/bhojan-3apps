
import { PrismaClient } from '@prisma/client';
const prisma = new PrismaClient();

async function check() {
  const vendorId = '17fa9e6b-622d-4537-a725-2ae93409089c';
  const mappings = await prisma.tenantVendorMapping.findMany({
    where: { vendor_id: vendorId },
    include: { tenant: true }
  });
  console.log('Mappings for vendor:', JSON.stringify(mappings, null, 2));

  const allTenants = await prisma.tenant.findMany();
  console.log('All Tenants:', JSON.stringify(allTenants, null, 2));
}

check();
