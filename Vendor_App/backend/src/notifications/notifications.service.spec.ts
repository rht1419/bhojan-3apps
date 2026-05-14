import { NotFoundException } from '@nestjs/common';
import { NotificationsService } from './notifications.service';

describe('NotificationsService', () => {
  const prisma = {
    deviceToken: { upsert: jest.fn(), findMany: jest.fn() },
    notificationLog: {
      findUnique: jest.fn(),
      findMany: jest.fn(),
      count: jest.fn(),
      update: jest.fn(),
      updateMany: jest.fn(),
      deleteMany: jest.fn(),
    },
    userNotificationPref: { findUnique: jest.fn(), upsert: jest.fn() },
  };
  const fcm = { sendToToken: jest.fn(), sendToTokens: jest.fn(), sendToTopic: jest.fn() };

  const service = new NotificationsService(prisma as never, fcm as never);

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('registerDevice calls deviceToken.upsert with correct user_id and fcm_token', async () => {
    prisma.deviceToken.upsert.mockResolvedValue({ id: 'dt-1' });

    await service.registerDevice('user-1', {
      fcm_token: 'token-1',
      platform: 'ANDROID' as never,
      app_type: 'USER' as never,
    });

    expect(prisma.deviceToken.upsert).toHaveBeenCalledWith({
      where: { fcm_token: 'token-1' },
      create: { user_id: 'user-1', fcm_token: 'token-1', platform: 'ANDROID', app_type: 'USER' },
      update: { user_id: 'user-1', platform: 'ANDROID', app_type: 'USER' },
    });
  });

  it('listNotifications returns cached DB results with next_cursor null when results <= limit', async () => {
    prisma.notificationLog.findMany.mockResolvedValue([{ id: 'n1', sent_at: new Date() }]);
    prisma.notificationLog.count.mockResolvedValue(4);

    const result = await service.listNotifications('user-1', undefined, 20);

    expect(result.next_cursor).toBeNull();
    expect(result.data).toHaveLength(1);
    expect(result.unread_count).toBe(4);
  });

  it('listNotifications sets next_cursor to last item id when more results exist', async () => {
    const rows = Array.from({ length: 4 }).map((_, i) => ({ id: `n${i + 1}`, sent_at: new Date() }));
    prisma.notificationLog.findMany.mockResolvedValue(rows);
    prisma.notificationLog.count.mockResolvedValue(3);

    const result = await service.listNotifications('user-1', undefined, 3);

    expect(result.data).toHaveLength(3);
    expect(result.next_cursor).toBe('n3');
  });

  it('listNotifications queries with sent_at < cursorRecord.sent_at when cursor provided', async () => {
    const cursorDate = new Date('2026-05-01T00:00:00.000Z');
    prisma.notificationLog.findUnique.mockResolvedValue({ id: 'cursor-1', sent_at: cursorDate, user_id: 'user-1' });
    prisma.notificationLog.findMany.mockResolvedValue([]);
    prisma.notificationLog.count.mockResolvedValue(0);

    await service.listNotifications('user-1', 'cursor-1', 20);

    expect(prisma.notificationLog.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { user_id: 'user-1', sent_at: { lt: cursorDate } },
      }),
    );
  });

  it('markRead throws NotFoundException when log not found or belongs to different user', async () => {
    prisma.notificationLog.findUnique.mockResolvedValue(null);
    await expect(service.markRead('user-1', 'n-1')).rejects.toThrow(NotFoundException);

    prisma.notificationLog.findUnique.mockResolvedValue({ id: 'n-1', user_id: 'user-2' });
    await expect(service.markRead('user-1', 'n-1')).rejects.toThrow(NotFoundException);
  });

  it('markRead updates is_read = true and read_at on happy path', async () => {
    prisma.notificationLog.findUnique.mockResolvedValue({ id: 'n-1', user_id: 'user-1' });
    prisma.notificationLog.update.mockResolvedValue({ id: 'n-1' });

    await expect(service.markRead('user-1', 'n-1')).resolves.toEqual({ success: true });
    expect(prisma.notificationLog.update).toHaveBeenCalledWith({
      where: { id: 'n-1' },
      data: { is_read: true, read_at: expect.any(Date) },
    });
  });

  it('markAllRead calls updateMany and returns success payload', async () => {
    prisma.notificationLog.updateMany.mockResolvedValue({ count: 5 });

    await expect(service.markAllRead('user-1')).resolves.toEqual({ success: true, updated: 5 });
  });

  it('unreadCount returns unread_count', async () => {
    prisma.notificationLog.count.mockResolvedValue(8);

    await expect(service.unreadCount('user-1')).resolves.toEqual({ unread_count: 8 });
  });

  it('getPreferences returns defaults when no UserNotificationPref row exists', async () => {
    prisma.userNotificationPref.findUnique.mockResolvedValue(null);

    await expect(service.getPreferences('user-1')).resolves.toEqual({
      push_order_updates: true,
      email_order_updates: true,
      sms_order_updates: false,
      push_promotions: true,
      push_broadcasts: true,
      email_digest: false,
    });
  });

  it('clearAllNotifications deletes all logs for user', async () => {
    prisma.notificationLog.deleteMany.mockResolvedValue({ count: 12 });

    await expect(service.clearAllNotifications('user-1')).resolves.toEqual({
      success: true,
      deleted: 12,
    });
    expect(prisma.notificationLog.deleteMany).toHaveBeenCalledWith({
      where: { user_id: 'user-1' },
    });
  });

  it('getPushPreferenceFlags returns defaults when row missing', async () => {
    prisma.userNotificationPref.findUnique.mockResolvedValue(null);

    await expect(service.getPushPreferenceFlags('user-1')).resolves.toEqual({
      push_order_updates: true,
      push_promotions: true,
      push_broadcasts: true,
    });
  });

  it('getConsumerFcmTokens returns USER tokens only', async () => {
    prisma.deviceToken.findMany.mockResolvedValue([{ fcm_token: 't1' }, { fcm_token: 't2' }]);

    await expect(service.getConsumerFcmTokens('user-1')).resolves.toEqual(['t1', 't2']);
    expect(prisma.deviceToken.findMany).toHaveBeenCalledWith({
      where: { user_id: 'user-1', app_type: 'USER' },
      select: { fcm_token: true },
    });
  });

  it('updatePreferences calls userNotificationPref.upsert with user_id', async () => {
    prisma.userNotificationPref.upsert.mockResolvedValue({ id: 'unp-1' });

    await service.updatePreferences('user-1', { push_promotions: false });

    expect(prisma.userNotificationPref.upsert).toHaveBeenCalledWith({
      where: { user_id: 'user-1' },
      create: { user_id: 'user-1', push_promotions: false },
      update: { push_promotions: false },
    });
  });
});
