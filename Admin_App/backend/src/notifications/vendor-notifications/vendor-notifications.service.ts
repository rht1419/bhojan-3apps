import { Injectable, NotFoundException } from '@nestjs/common';
import { AppType } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import { FcmService } from '../fcm.service.js';
import { RegisterDeviceDto } from '../dto/register-device.dto.js';

@Injectable()
export class VendorNotificationsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly fcm: FcmService,
  ) {}

  async registerDevice(userId: string, dto: RegisterDeviceDto) {
    const appType = dto.app_type ?? AppType.VENDOR;
    await this.prisma.deviceToken.upsert({
      where: { fcm_token: dto.fcm_token },
      create: { user_id: userId, fcm_token: dto.fcm_token, platform: dto.platform, app_type: appType },
      update: { user_id: userId, platform: dto.platform, app_type: appType },
    });
    return { success: true };
  }

  /**
   * Idempotent unregister called on logout to stop this device from receiving
   * pushes that were addressed to the previous vendor session.
   */
  async unregisterDevice(userId: string, fcmToken: string) {
    if (!fcmToken) return { success: true };
    await this.prisma.deviceToken.deleteMany({
      where: { fcm_token: fcmToken, user_id: userId },
    });
    return { success: true };
  }

  async listNotifications(userId: string) {
    const notifications = await this.prisma.notificationLog.findMany({
      where: { user_id: userId },
      orderBy: { sent_at: 'desc' },
      take: 50,
    });
    return { data: notifications, total: notifications.length };
  }

  async markRead(userId: string, id: string) {
    const log = await this.prisma.notificationLog.findUnique({ where: { id } });
    if (!log || log.user_id !== userId) throw new NotFoundException({ code: 'NOTIFICATION_NOT_FOUND', message: 'Notification not found.' });

    await this.prisma.notificationLog.update({ where: { id }, data: { is_read: true, read_at: new Date() } });
    return { success: true };
  }

  async testPush(userId: string) {
    const tokens = await this.prisma.deviceToken.findMany({
      where: { user_id: userId, app_type: 'VENDOR' },
      select: { fcm_token: true },
    });
    if (!tokens.length) return { sent: false, reason: 'No registered device tokens.' };

    await this.fcm.sendToTokens(tokens.map(t => t.fcm_token), {
      title: 'Test Notification',
      body: 'Your Bhojan vendor app notifications are working correctly.',
      data: { type: 'TEST' },
    });
    return { sent: true, tokens_count: tokens.length };
  }
}
