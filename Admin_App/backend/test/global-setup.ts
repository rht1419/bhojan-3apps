import * as dotenv from 'dotenv';
import { join } from 'path';

// This runs ONCE before the entire test suite, before any module is loaded.
// It sets process.env variables so NestJS/Prisma pick up the test DB.
export default async function globalSetup() {
  dotenv.config({ path: join(__dirname, '../.env.test'), override: true });

  // Hard safety check — abort if not pointing at the test Supabase project
  const TEST_DB_PROJECT = 'fmnreylgjtgfjusvadss';
  if (!process.env.DATABASE_URL?.includes(TEST_DB_PROJECT)) {
    console.error('\n🚨 SAFETY ABORT: DATABASE_URL does not point to the test database!');
    console.error('   Current DATABASE_URL:', process.env.DATABASE_URL?.slice(0, 60) + '...');
    console.error('   Tests would TRUNCATE your real database. Aborting.\n');
    process.exit(1);
  }

  console.log('✅ E2E Test DB confirmed:', TEST_DB_PROJECT);
}
