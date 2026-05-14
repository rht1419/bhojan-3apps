import { PrismaClient } from '@prisma/client';

// NOTE: .env.test is loaded in test/global-setup.ts (runs before this file)
// process.env already has the test DB variables set.

const prisma = new PrismaClient();

beforeAll(async () => {
  // Clear all tables before the test suite runs
  try {
    const tablenames = await prisma.$queryRaw<Array<{ tablename: string }>>`
      SELECT tablename FROM pg_tables WHERE schemaname='public'
    `;

    const tables = tablenames
      .map(({ tablename }) => tablename)
      .filter((name) => name !== '_prisma_migrations')
      .map((name) => `"${name}"`)
      .join(', ');

    if (tables.length > 0) {
      await prisma.$executeRawUnsafe(`TRUNCATE TABLE ${tables} CASCADE;`);
      console.log(`✅ Cleared ${tablenames.length} tables in test DB`);
    } else {
      console.warn('⚠️  No tables found to clear');
    }
  } catch (error) {
    console.error('Failed to clear database:', error);
  }
});

afterAll(async () => {
  await prisma.$disconnect();
});
