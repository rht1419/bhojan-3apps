import { PrismaClient } from '@prisma/client';
import { writeFileSync } from 'fs';
import { join } from 'path';

const prisma = new PrismaClient();

async function main() {
  const tables = (await prisma.$queryRawUnsafe<{ table_name: string }[]>(
    `
    SELECT table_name
    FROM information_schema.tables
    WHERE table_schema = 'public'
      AND table_type = 'BASE TABLE'
      AND table_name <> '_prisma_migrations'
    ORDER BY table_name ASC
    `,
  )).map((t) => t.table_name);

  const output: Record<string, unknown[]> = {};
  for (const table of tables) {
    output[table] = await prisma.$queryRawUnsafe(`SELECT * FROM "${table}"`);
  }

  const now = new Date();
  const stamp = now.toISOString().replace(/[:.]/g, '-');
  const outPath = join(process.cwd(), `database-full-export-${stamp}.json`);

  writeFileSync(outPath, JSON.stringify(output, null, 2), 'utf8');
  console.log(`Database export written to: ${outPath}`);
  console.log(`Tables exported: ${tables.length}`);
}

main()
  .catch((err) => {
    console.error(err);
    process.exitCode = 1;
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
