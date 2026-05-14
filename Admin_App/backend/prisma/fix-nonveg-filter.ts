/**
 * One-time fix: deactivate NON_VEG items for VEG-only cuisines
 * so the Non-Veg filter on the home screen doesn't return all vendors.
 *
 * VEG-only cuisines: 'South Indian', 'Café', 'Healthy'
 * Mixed/Non-veg cuisines (keep NON_VEG items): 'North Indian', 'Multi-Cuisine', 'Chinese', 'Continental'
 */
import { PrismaClient, FoodType } from '@prisma/client';

const prisma = new PrismaClient();

const VEG_ONLY_CUISINES = ['South Indian', 'Café', 'Healthy'];

async function main() {
  const vegOnlyVendors = await prisma.vendorProfile.findMany({
    where: { cuisine: { in: VEG_ONLY_CUISINES } },
    select: { id: true, business_name: true, cuisine: true },
  });

  console.log(`Found ${vegOnlyVendors.length} VEG-only vendors:`);
  for (const v of vegOnlyVendors) {
    console.log(`  - ${v.business_name} (${v.cuisine})`);
    const result = await prisma.menuItem.updateMany({
      where: { vendor_id: v.id, food_type: FoodType.NON_VEG },
      data: { is_active: false },
    });
    console.log(`    → deactivated ${result.count} NON_VEG item(s)`);
  }

  console.log('\nDone. Non-Veg filter will now exclude VEG-only cafes.');
}

main()
  .catch(console.error)
  .finally(() => prisma.$disconnect());
