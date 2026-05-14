import { PrismaClient } from '@prisma/client';
const prisma = new PrismaClient();

async function main() {
  const vendors = await prisma.vendorProfile.findMany({
    where: { business_name: { contains: 'Protein Bar', mode: 'insensitive' } },
  });
  console.log('Search Results for "Protein Bar":');
  vendors.forEach(v => {
    console.log(`- ${v.business_name}: ID=${v.id}, UserID=${v.user_id}`);
  });
  
  if (vendors.length === 0) {
    const all = await prisma.vendorProfile.findMany({ take: 5 });
    console.log('No Protein Bar found. Some existing vendors:');
    all.forEach(v => console.log(`- ${v.business_name}: ID=${v.id}`));
  }
}

main().catch(console.error).finally(() => prisma.$disconnect());
