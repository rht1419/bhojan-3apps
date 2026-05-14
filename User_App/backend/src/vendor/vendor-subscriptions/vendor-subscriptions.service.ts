import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectQueue } from '@nestjs/bull';
import type { Queue } from 'bull';
import { RecurringFrequency } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import { FcmService } from '../../notifications/fcm.service.js';
import { NotificationsService } from '../../notifications/notifications.service.js';

function computeNextOrderAt(frequency: RecurringFrequency, from: Date): Date {
  const next = new Date(from);
  switch (frequency) {
    case 'DAILY':
      next.setDate(next.getDate() + 1);
      break;
    case 'WEEKDAYS':
      next.setDate(next.getDate() + 1);
      while (next.getDay() === 0 || next.getDay() === 6) next.setDate(next.getDate() + 1);
      break;
    case 'WEEKLY':
      next.setDate(next.getDate() + 7);
      break;
  }
  return next;
}

@Injectable()
export class VendorSubscriptionsService {
  constructor(
    private readonly prisma: PrismaService,
    @InjectQueue('recurring-orders') private readonly recurringQueue: Queue,
    private readonly notificationsService: NotificationsService,
    private readonly fcmService: FcmService,
  ) {}

  async listSubscriptions(userId: string) {
    const vendor = await this.prisma.vendorProfile.findUnique({ where: { user_id: userId } });
    if (!vendor) {
      throw new NotFoundException({
        code: 'VENDOR_PROFILE_NOT_FOUND',
        message: 'Vendor profile not found.',
      });
    }
    return this.prisma.recurringOrder.findMany({
      where: { vendor_id: vendor.id },
      include: {
        user: { select: { id: true, full_name: true, email: true } },
        pauses: { where: { resumed_at: null } },
      },
      orderBy: { created_at: 'desc' },
    });
  }

  async pauseSubscription(userId: string, id: string, dto: { reason?: string }) {
    const vendor = await this.prisma.vendorProfile.findUnique({ where: { user_id: userId } });
    if (!vendor) {
      throw new NotFoundException({
        code: 'VENDOR_PROFILE_NOT_FOUND',
        message: 'Vendor profile not found.',
      });
    }

    const record = await this.prisma.recurringOrder.findUnique({ where: { id } });
    if (!record) {
      throw new NotFoundException({
        code: 'RECURRING_ORDER_NOT_FOUND',
        message: 'Recurring order not found.',
      });
    }
    if (record.vendor_id !== vendor.id) {
      throw new ForbiddenException({
        code: 'FORBIDDEN',
        message: 'You are not allowed to modify this subscription.',
      });
    }

    const openPause = await this.prisma.subscriptionPause.findFirst({
      where: { subscription_id: id, resumed_at: null },
      select: { id: true },
    });
    if (openPause) {
      throw new BadRequestException({
        code: 'SUBSCRIPTION_ALREADY_PAUSED',
        message: 'Subscription is already paused.',
      });
    }

    await this.prisma.subscriptionPause.create({
      data: {
        subscription_id: id,
        paused_by_role: 'VENDOR',
        reason: dto.reason,
      },
    });
    await this.prisma.recurringOrder.update({
      where: { id },
      data: { is_active: false },
    });
    await this.recurringQueue.removeJobs(`recurring:${id}`);
    await this.prisma.notificationLog.create({
      data: {
        user_id: record.user_id,
        title: 'Subscription Paused',
        body: `Your recurring order has been paused by the vendor. Reason: ${dto.reason ?? 'Not specified'}`,
        type: 'SUBSCRIPTION_PAUSED',
      },
    });
    const prefs = await this.notificationsService.getPushPreferenceFlags(record.user_id);
    const tokens = await this.notificationsService.getConsumerFcmTokens(record.user_id);
    if (tokens.length > 0 && prefs.push_order_updates) {
      await this.fcmService.sendToTokens(tokens, {
        title: 'Subscription Paused',
        body: `Your recurring order was paused. Reason: ${dto.reason ?? 'Not specified'}`,
        data: { type: 'SUBSCRIPTION_PAUSED' },
      });
    }
    return { success: true };
  }

  async resumeSubscription(userId: string, id: string) {
    const vendor = await this.prisma.vendorProfile.findUnique({ where: { user_id: userId } });
    if (!vendor) {
      throw new NotFoundException({
        code: 'VENDOR_PROFILE_NOT_FOUND',
        message: 'Vendor profile not found.',
      });
    }

    const record = await this.prisma.recurringOrder.findUnique({ where: { id } });
    if (!record) {
      throw new NotFoundException({
        code: 'RECURRING_ORDER_NOT_FOUND',
        message: 'Recurring order not found.',
      });
    }
    if (record.vendor_id !== vendor.id) {
      throw new ForbiddenException({
        code: 'FORBIDDEN',
        message: 'You are not allowed to modify this subscription.',
      });
    }

    const openPause = await this.prisma.subscriptionPause.findFirst({
      where: { subscription_id: id, resumed_at: null },
      select: { id: true },
    });
    if (!openPause) {
      throw new BadRequestException({
        code: 'NO_OPEN_PAUSE',
        message: 'No active pause found for this subscription.',
      });
    }

    await this.prisma.subscriptionPause.update({
      where: { id: openPause.id },
      data: { resumed_at: new Date() },
    });
    const base = record.next_order_at ?? new Date();
    let nextOrderAt =
      base.getTime() > Date.now() ? base : computeNextOrderAt(record.frequency, base);
    for (let i = 0; i < 370 && nextOrderAt.getTime() <= Date.now(); i++) {
      nextOrderAt = computeNextOrderAt(record.frequency, nextOrderAt);
    }
    await this.prisma.recurringOrder.update({
      where: { id },
      data: { is_active: true, next_order_at: nextOrderAt },
    });
    await this.recurringQueue.add(
      'auto-place-order',
      { recurring_order_id: id },
      { delay: Math.max(0, nextOrderAt.getTime() - Date.now()), jobId: `recurring:${id}` },
    );
    await this.prisma.notificationLog.create({
      data: {
        user_id: record.user_id,
        title: 'Subscription Resumed',
        body: 'Your recurring order has been resumed by the vendor.',
        type: 'SUBSCRIPTION_RESUMED',
      },
    });
    const prefsResume = await this.notificationsService.getPushPreferenceFlags(record.user_id);
    const tokensResume = await this.notificationsService.getConsumerFcmTokens(record.user_id);
    if (tokensResume.length > 0 && prefsResume.push_order_updates) {
      await this.fcmService.sendToTokens(tokensResume, {
        title: 'Subscription Resumed',
        body: 'Your recurring order has been resumed by the vendor.',
        data: { type: 'SUBSCRIPTION_RESUMED' },
      });
    }
    return { success: true };
  }
}
