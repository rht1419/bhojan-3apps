import { Injectable, NotFoundException } from '@nestjs/common';
import { AppType } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service.js';
import { FcmService } from './fcm.service.js';
import { RegisterDeviceDto } from './dto/register-device.dto.js';
import { UpdateNotificationPrefDto } from './dto/update-notification-pref.dto.js';

/** Effective push toggles when deciding whether to send FCM (defaults match getPreferences). */
export type UserPushPreferenceFlags = {
  push_order_updates: boolean;
  push_promotions: boolean;
  push_broadcasts: boolean;
};

@Injectable()
export class NotificationsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly fcm: FcmService,
  ) {}

  async registerDevice(userId: string, dto: RegisterDeviceDto) {
    const appType = dto.app_type ?? AppType.USER;
    await this.prisma.deviceToken.upsert({
      where: { fcm_token: dto.fcm_token },
      create: { user_id: userId, fcm_token: dto.fcm_token, platform: dto.platform, app_type: appType },
      update: { user_id: userId, platform: dto.platform, app_type: appType },
    });
    return { success: true };
  }

  /**
   * Remove the caller's claim on a device FCM token (called on logout).
   * Idempotent: tolerant of a token that no longer exists or belongs to a
   * different user — we silently no-op so stale clients don't error out.
   */
  async unregisterDevice(userId: string, fcmToken: string) {
    if (!fcmToken) return { success: true };
    await this.prisma.deviceToken.deleteMany({
      where: { fcm_token: fcmToken, user_id: userId },
    });
    return { success: true };
  }

  async listNotifications(userId: string, cursor?: string, limit = 20) {
    const take = Math.min(limit, 50);
    const where: { user_id: string; sent_at?: { lt: Date } } = { user_id: userId };
    if (cursor) {
      const cursorRecord = await this.prisma.notificationLog.findUnique({ where: { id: cursor } });
      if (cursorRecord) where.sent_at = { lt: cursorRecord.sent_at };
    }

    const [data, unreadCount] = await Promise.all([
      this.prisma.notificationLog.findMany({ where, orderBy: { sent_at: 'desc' }, take: take + 1 }),
      this.prisma.notificationLog.count({ where: { user_id: userId, is_read: false } }),
    ]);

    const hasMore = data.length > take;
    const items = hasMore ? data.slice(0, take) : data;

    return {
      data: items,
      next_cursor: hasMore ? items[items.length - 1].id : null,
      unread_count: unreadCount,
    };
  }

  async markRead(userId: string, id: string) {
    const log = await this.prisma.notificationLog.findUnique({ where: { id } });
    if (!log || log.user_id !== userId) throw new NotFoundException({ code: 'NOTIFICATION_NOT_FOUND', message: 'Notification not found.' });

    await this.prisma.notificationLog.update({ where: { id }, data: { is_read: true, read_at: new Date() } });
    return { success: true };
  }

  async markAllRead(userId: string) {
    const { count } = await this.prisma.notificationLog.updateMany({
      where: { user_id: userId, is_read: false },
      data: { is_read: true, read_at: new Date() },
    });
    return { success: true, updated: count };
  }

  async unreadCount(userId: string) {
    const count = await this.prisma.notificationLog.count({ where: { user_id: userId, is_read: false } });
    return { unread_count: count };
  }

  /** Used by workers before sending consumer FCM (defaults when no pref row). */
  async getPushPreferenceFlags(userId: string): Promise<UserPushPreferenceFlags> {
    const row = await this.prisma.userNotificationPref.findUnique({
      where: { user_id: userId },
      select: {
        push_order_updates: true,
        push_promotions: true,
        push_broadcasts: true,
      },
    });
    return {
      push_order_updates: row?.push_order_updates ?? true,
      push_promotions: row?.push_promotions ?? true,
      push_broadcasts: row?.push_broadcasts ?? true,
    };
  }

  /** FCM tokens for the consumer app only. */
  async getConsumerFcmTokens(userId: string): Promise<string[]> {
    const rows = await this.prisma.deviceToken.findMany({
      where: { user_id: userId, app_type: AppType.USER },
      select: { fcm_token: true },
    });
    return rows.map((r) => r.fcm_token);
  }

  async clearAllNotifications(userId: string) {
    const result = await this.prisma.notificationLog.deleteMany({
      where: { user_id: userId },
    });
    return { success: true, deleted: result.count };
  }

  async getPreferences(userId: string) {
    const prefs = await this.prisma.userNotificationPref.findUnique({ where: { user_id: userId } });
    return prefs ?? {
      push_order_updates: true, email_order_updates: true, sms_order_updates: false,
      push_promotions: true, push_broadcasts: true, email_digest: false,
    };
  }

  async updatePreferences(userId: string, dto: UpdateNotificationPrefDto) {
    const prefs = await this.prisma.userNotificationPref.upsert({
      where: { user_id: userId },
      create: { user_id: userId, ...dto },
      update: dto,
    });
    return prefs;
  }

  async trackBroadcastOpen(userId: string, broadcastId: string) {
    // Find the delivery log for this user and broadcast
    const log = await this.prisma.notificationDeliveryLog.findFirst({
      where: { broadcast_id: broadcastId, user_id: userId }
    });

    if (log && !log.opened) {
      await this.prisma.notificationDeliveryLog.update({
        where: { id: log.id },
        data: {
          opened: true,
          opened_at: new Date()
        }
      });
    }

    return { success: true };
  }
}
