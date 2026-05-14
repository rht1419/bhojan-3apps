import { ForbiddenException, NotFoundException } from '@nestjs/common';
import { VendorSubscriptionsService } from './vendor-subscriptions.service';

describe('VendorSubscriptionsService', () => {
  const prisma = {
    vendorProfile: { findUnique: jest.fn() },
    recurringOrder: { findMany: jest.fn(), findUnique: jest.fn(), update: jest.fn() },
    subscriptionPause: { create: jest.fn(), findFirst: jest.fn(), update: jest.fn() },
    notificationLog: { create: jest.fn() },
  };
  const queue = { add: jest.fn(), getJob: jest.fn(), removeJobs: jest.fn() };
  const notificationsService = {
    getPushPreferenceFlags: jest.fn().mockResolvedValue({
      push_order_updates: true,
      push_promotions: true,
      push_broadcasts: true,
    }),
    getConsumerFcmTokens: jest.fn().mockResolvedValue([]),
  };
  const fcmService = { sendToTokens: jest.fn() };

  const service = new VendorSubscriptionsService(
    prisma as never,
    queue as never,
    notificationsService as never,
    fcmService as never,
  );

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('listSubscriptions throws NotFoundException when vendor not found', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue(null);

    await expect(service.listSubscriptions('vendor-user-1')).rejects.toThrow(NotFoundException);
  });

  it('listSubscriptions returns subscriptions for vendor', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.recurringOrder.findMany.mockResolvedValue([{ id: 'ro-1' }]);

    const result = await service.listSubscriptions('vendor-user-1');

    expect(prisma.recurringOrder.findMany).toHaveBeenCalledWith(
      expect.objectContaining({ where: { vendor_id: 'vp-1' } }),
    );
    expect(result).toEqual([{ id: 'ro-1' }]);
  });

  it('pauseSubscription throws ForbiddenException when subscription belongs to different vendor', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.recurringOrder.findUnique.mockResolvedValue({ id: 'ro-1', vendor_id: 'vp-2' });

    await expect(service.pauseSubscription('vendor-user-1', 'ro-1', { reason: 'Busy' })).rejects.toThrow(ForbiddenException);
  });

  it("pauseSubscription creates SubscriptionPause with paused_by_role VENDOR and sets is_active false", async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.recurringOrder.findUnique.mockResolvedValue({ id: 'ro-1', vendor_id: 'vp-1', user_id: 'user-1' });
    prisma.subscriptionPause.findFirst.mockResolvedValue(null);
    prisma.subscriptionPause.create.mockResolvedValue({ id: 'sp-1' });
    prisma.recurringOrder.update.mockResolvedValue({ id: 'ro-1', is_active: false });
    prisma.notificationLog.create.mockResolvedValue({ id: 'nl-1' });

    await expect(service.pauseSubscription('vendor-user-1', 'ro-1', { reason: 'Busy' })).resolves.toEqual({ success: true });
    expect(prisma.subscriptionPause.create).toHaveBeenCalledWith({
      data: { subscription_id: 'ro-1', paused_by_role: 'VENDOR', reason: 'Busy' },
    });
    expect(prisma.recurringOrder.update).toHaveBeenCalledWith({ where: { id: 'ro-1' }, data: { is_active: false } });
  });

  it('resumeSubscription closes open pause, sets is_active true, and re-enqueues Bull job', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.recurringOrder.findUnique.mockResolvedValue({
      id: 'ro-1',
      vendor_id: 'vp-1',
      user_id: 'user-1',
      frequency: 'DAILY',
    });
    prisma.subscriptionPause.findFirst.mockResolvedValue({ id: 'sp-1' });
    prisma.subscriptionPause.update.mockResolvedValue({ id: 'sp-1' });
    prisma.recurringOrder.update.mockResolvedValue({ id: 'ro-1', is_active: true });
    prisma.notificationLog.create.mockResolvedValue({ id: 'nl-1' });

    await expect(service.resumeSubscription('vendor-user-1', 'ro-1')).resolves.toEqual({ success: true });
    expect(prisma.subscriptionPause.update).toHaveBeenCalledWith({
      where: { id: 'sp-1' },
      data: { resumed_at: expect.any(Date) },
    });
    expect(prisma.recurringOrder.update).toHaveBeenCalledWith({
      where: { id: 'ro-1' },
      data: { is_active: true, next_order_at: expect.any(Date) },
    });
    expect(queue.add).toHaveBeenCalledWith(
      'auto-place-order',
      { recurring_order_id: 'ro-1' },
      expect.objectContaining({ jobId: 'recurring:ro-1' }),
    );
  });
});
