import { Test, TestingModule } from '@nestjs/testing';
import { INestApplication } from '@nestjs/common';
import { AppModule } from './../src/app.module.js';
import { PrismaClient } from '@prisma/client';
import { getQueueToken } from '@nestjs/bull';
import { Queue } from 'bull';

describe('Queues (e2e)', () => {
  let app: INestApplication;
  let prisma: PrismaClient;
  let refundQueue: Queue;

  let tenantId: string;
  let siteId: string;
  let vendorId: string;
  let userId: string;
  let orderId: string;
  let refundId: string;

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    await app.init();

    prisma = new PrismaClient();
    refundQueue = app.get<Queue>(getQueueToken('refund-processing'));

    // Setup Test Data
    const tenant = await prisma.tenant.create({
      data: { name: 'Test Tenant Queue', domain: 'testqueue.com' }
    });
    tenantId = tenant.id;

    const site = await prisma.tenantSite.create({
      data: { name: 'HQ Queue', tenant_id: tenantId }
    });
    siteId = site.id;

    const user = await prisma.user.create({
      data: {
        phone: '+1122334477',
        full_name: 'Queue Tester',
        role: 'USER',
        tenant_id: tenantId,
        wallet: { create: { balance: 1000, tenant_id: tenantId } }
      }
    });
    userId = user.id;

    const vendor = await prisma.vendorProfile.create({
      data: {
        user: { create: { phone: '+5544332233', full_name: 'Vendor Queue', role: 'VENDOR', tenant_id: tenantId } },
        business_name: 'Queue Test Resto',
        accepts_orders: true,
        is_open: true
      }
    });
    vendorId = vendor.id;

    // Create a Cancelled Order (eligible for refund)
    const order = await prisma.order.create({
      data: {
        tenant_id: tenantId,
        site_id: siteId,
        user_id: userId,
        vendor_id: vendorId,
        order_number: `QUEUE-TEST-${Date.now()}`,
        delivery_type: 'TAKEAWAY',
        status: 'CANCELLED',
        subtotal: 50.0,
        total_amount: 50.0,
        payment_method: 'WALLET',
        wallet_amount_used: 50.0,
      }
    });
    orderId = order.id;

    // Create a Pending Refund — requires initiated_by and requested_by (user IDs)
    const refund = await prisma.refund.create({
      data: {
        order_id: orderId,
        amount: 50.0,
        reason: 'Order cancelled by vendor',
        status: 'PENDING',
        initiated_by: userId,
        requested_by: userId,
      }
    });
    refundId = refund.id;
  });

  afterAll(async () => {
    await refundQueue.empty();
    await prisma.$disconnect();
    await app.close();
  });

  it('should process a refund job from the queue and update wallet balance', async () => {
    // Check initial wallet balance
    const walletBefore = await prisma.userWallet.findUnique({ where: { user_id: userId } });
    expect(Number(walletBefore?.balance)).toBe(1000);

    // Add job to the queue
    await refundQueue.add('process-refund', { refund_id: refundId });

    // Poll for up to 5 seconds for the queue to process
    let isProcessed = false;
    for (let i = 0; i < 10; i++) {
      await new Promise(resolve => setTimeout(resolve, 500));
      const updatedRefund = await prisma.refund.findUnique({ where: { id: refundId } });
      if (updatedRefund?.status === 'PROCESSED') {
        isProcessed = true;
        break;
      }
    }

    expect(isProcessed).toBe(true);

    // Verify wallet balance increased by 50
    const walletAfter = await prisma.userWallet.findUnique({ where: { user_id: userId } });
    expect(Number(walletAfter?.balance)).toBe(1050);

    // Verify wallet transaction created
    const tx = await prisma.walletTransaction.findFirst({
      where: { order_id: orderId, type: 'REFUND' }
    });
    expect(tx).toBeDefined();
    expect(Number(tx?.amount)).toBe(50);
  });
});
