import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  await prisma.$executeRawUnsafe(`
    CREATE OR REPLACE FUNCTION fn_validate_order_transition()
    RETURNS TRIGGER AS $$
    BEGIN
        -- Bypass for Admin overrides
        IF current_setting('app.is_admin', true) = 'true' THEN
            RETURN NEW;
        END IF;

        -- No-op if status hasn't changed
        IF OLD.status = NEW.status THEN
            RETURN NEW;
        END IF;

        -- PLACED -> can move to ACCEPTED, REJECTED, CANCELLED
        IF OLD.status = 'PLACED'
           AND NEW.status IN ('ACCEPTED', 'REJECTED', 'CANCELLED') THEN
            RETURN NEW;
        END IF;

        -- ACCEPTED -> can move to PREPARING, READY, COMPLETED, CANCELLED
        IF OLD.status = 'ACCEPTED'
           AND NEW.status IN ('PREPARING', 'READY', 'COMPLETED', 'CANCELLED') THEN
            RETURN NEW;
        END IF;

        -- PREPARING -> can only move to READY
        IF OLD.status = 'PREPARING'
           AND NEW.status = 'READY' THEN
            RETURN NEW;
        END IF;

        -- READY -> can only move to COMPLETED
        IF OLD.status = 'READY'
           AND NEW.status = 'COMPLETED' THEN
            RETURN NEW;
        END IF;

        RAISE EXCEPTION
            'Invalid order status transition: % -> %',
            OLD.status,
            NEW.status;
    END;
    $$ LANGUAGE plpgsql;
  `);
  console.log('Successfully updated fn_validate_order_transition trigger.');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
