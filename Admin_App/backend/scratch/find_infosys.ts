import { PrismaClient } from '@prisma/client';
const prisma = new PrismaClient();

async function main() {
  const tenants = await prisma.tenant.findMany({
    where: { name: { contains: 'Infosys', mode: 'insensitive' } },
  });
  console.log('Search Results for "Infosys":');
  tenants.forEach(t => {
    console.log(`- ${t.name}: ID=${t.id}`);
  });
}

main().catch(console.error).finally(() => prisma.$disconnect());
