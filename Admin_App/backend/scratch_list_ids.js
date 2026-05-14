
import { PrismaClient } from '@prisma/client';
const prisma = new PrismaClient();

async function main() {
  const vendors = await prisma.vendorProfile.findMany({
    select: {
      id: true,
      business_name: true,
      tenant_mappings: {
        select: {
          tenant: {
            select: {
              id: true,
              name: true
            }
          }
        }
      },
      categories: {
        where: { is_active: true },
        select: {
          id: true,
          name: true
        }
      }
    }
  });

  console.log('\n--- VENDOR & CATEGORY LIST FOR TESTING ---\n');
  vendors.forEach(v => {
    const tenants = v.tenant_mappings.map(m => m.tenant?.name).join(', ');
    console.log(`Vendor: ${v.business_name}`);
    console.log(`Vendor UUID: ${v.id}`);
    console.log(`Assigned To Tenants: ${tenants || 'NONE'}`);
    
    if (v.categories.length > 0) {
      console.log('Categories:');
      v.categories.forEach(c => {
        console.log(`  - ${c.name}: ${c.id}`);
      });
    } else {
      console.log('Categories: NONE');
    }
    console.log('----------------------------');
  });
}

main().catch(console.error).finally(() => prisma.$disconnect());
