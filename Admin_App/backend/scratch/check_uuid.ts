import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  const uuid = '17fa9e6b-622d-4537-a725-2ae93409089c';
  
  const vendor = await prisma.vendorProfile.findUnique({
    where: { id: uuid },
    select: { id: true, business_name: true, user_id: true }
  });
  
  console.log('Vendor search result:', vendor);
  
  const promos = await prisma.promotion.findMany({
    where: {
      OR: [
        { target_id: uuid },
        { id: uuid }
      ]
    }
  });
  
  console.log('Promotions search result:', promos);
}

main()
  .catch(e => console.error(e))
  .finally(() => prisma.$disconnect());
