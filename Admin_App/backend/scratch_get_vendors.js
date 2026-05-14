
import { PrismaClient } from '@prisma/client';
const prisma = new PrismaClient();

async function main() {
  const mappings = await prisma.tenantVendorMapping.findMany({
    where: {
      tenant: {
        name: { contains: 'Capgemini', mode: 'insensitive' }
      }
    },
    include: {
      vendor: true
    }
  });

  console.log('--- CAPGEMINI VENDORS ---');
  mappings.forEach(m => {
    console.log(`${m.vendor.business_name} | ${m.vendor_id}`);
  });
}

main().catch(console.error).finally(() => prisma.$disconnect());
