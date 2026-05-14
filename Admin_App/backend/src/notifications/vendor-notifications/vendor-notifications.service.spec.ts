import { NotFoundException } from '@nestjs/common';
import { VendorNotificationsService } from './vendor-notifications.service';

describe('VendorNotificationsService', () => {
  const prisma = {
    deviceToken: { upsert: jest.fn(), findMany: jest.fn() },
    notificationLog: { findUnique: jest.fn(), findMany: jest.fn(), update: jest.fn() },
  };
  const fcm = { sendToTokens: jest.fn() };

  const service = new VendorNotificationsService(prisma as never, fcm as never);

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('registerDevice calls deviceToken.upsert with correct fields', async () => {
    prisma.deviceToken.upsert.mockResolvedValue({ id: 'dt-1' });

    await service.registerDevice('vendor-user-1', {
      fcm_token: 'token-1',
      platform: 'ANDROID' as never,
      app_type: 'VENDOR' as never,
    });

    expect(prisma.deviceToken.upsert).toHaveBeenCalledWith({
      where: { fcm_token: 'token-1' },
      create: { user_id: 'vendor-user-1', fcm_token: 'token-1', platform: 'ANDROID', app_type: 'VENDOR' },
      update: { user_id: 'vendor-user-1', platform: 'ANDROID', app_type: 'VENDOR' },
    });
  });

  it('listNotifications returns data and total with at most 50 items', async () => {
    const rows = Array.from({ length: 50 }).map((_, i) => ({ id: `n${i + 1}` }));
    prisma.notificationLog.findMany.mockResolvedValue(rows);

    const result = await service.listNotifications('vendor-user-1');

    expect(prisma.notificationLog.findMany).toHaveBeenCalledWith({
      where: { user_id: 'vendor-user-1' },
      orderBy: { sent_at: 'desc' },
      take: 50,
    });
    expect(result).toEqual({ data: rows, total: 50 });
  });

  it('markRead throws NotFoundException when notification not found or belongs to different user', async () => {
    prisma.notificationLog.findUnique.mockResolvedValue(null);
    await expect(service.markRead('vendor-user-1', 'n-1')).rejects.toThrow(NotFoundException);

    prisma.notificationLog.findUnique.mockResolvedValue({ id: 'n-1', user_id: 'other-user' });
    await expect(service.markRead('vendor-user-1', 'n-1')).rejects.toThrow(NotFoundException);
  });

  it('testPush returns sent false when no device tokens registered', async () => {
    prisma.deviceToken.findMany.mockResolvedValue([]);

    await expect(service.testPush('vendor-user-1')).resolves.toEqual({
      sent: false,
      reason: 'No registered device tokens.',
    });
  });

  it('testPush calls fcm.sendToTokens with all VENDOR tokens and returns sent true', async () => {
    prisma.deviceToken.findMany.mockResolvedValue([{ fcm_token: 't1' }, { fcm_token: 't2' }]);
    fcm.sendToTokens.mockResolvedValue(undefined);

    await expect(service.testPush('vendor-user-1')).resolves.toEqual({ sent: true, tokens_count: 2 });
    expect(fcm.sendToTokens).toHaveBeenCalledWith(['t1', 't2'], {
      title: 'Test Notification',
      body: 'Your Bhojan vendor app notifications are working correctly.',
      data: { type: 'TEST' },
    });
  });
});
