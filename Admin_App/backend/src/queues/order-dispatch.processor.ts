import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { FcmService } from '../notifications/fcm.service.js';

export interface OrderDispatchJob {
  order_id: string;
  vendor_profile_id: string;
}

@Processor('order-dispatch')
export class OrderDispatchProcessor {
  private readonly logger = new Logger(OrderDispatchProcessor.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly fcmService: FcmService,
  ) {}

  @Process('dispatch')
  async handle(job: Job<OrderDispatchJob>): Promise<void> {
    const { order_id, vendor_profile_id } = job.data;

    try {
      const order = await this.prisma.order.findUnique({
        where: { id: order_id },
        include: {
          items: true,
          user: true,
        },
      });

      if (!order) {
        this.logger.error(`Order ${order_id} not found for dispatch`);
        return;
      }

      const vendorProfile = await this.prisma.vendorProfile.findUnique({
        where: { id: vendor_profile_id },
        include: {
          user: {
            include: {
              device_tokens: true,
            },
          },
        },
      });

      if (!vendorProfile || !vendorProfile.user) {
        this.logger.error(`Vendor profile ${vendor_profile_id} or its user not found`);
        return;
      }

      // Socket.IO new_order + user my_orders_refresh are emitted synchronously from OrdersService.emitPlacedOrderRealtime
      // so UIs update even when this Bull job is delayed or Redis is slow.

      const fcmTokens = vendorProfile.user.device_tokens
        .filter((t) => t.app_type === 'VENDOR')
        .map((t) => t.fcm_token);

      if (fcmTokens.length > 0) {
        // `tag` = order_id so all updates about this order replace the same
        // notification on the vendor's device instead of stacking. Channel
        // `bhojan_order_progress` is the high-importance, "ongoing" channel the
        // client creates in NotificationService.
        await this.fcmService.sendToTokens(fcmTokens, {
          title: 'New Order Received',
          body: `Order #${order.order_number} has been placed.`,
          data: {
            order_id,
            type: 'NEW_ORDER',
            status: 'PLACED',
            order_number: order.order_number,
            is_terminal: 'false',
            deep_link: `/vendor/orders/${order_id}`,
          },
          android: {
            tag: `order:${order_id}`,
            channelId: 'bhojan_order_progress',
            notificationPriority: 'PRIORITY_MAX',
          },
        });
      }

      await this.prisma.notificationLog.create({
        data: {
          user_id: vendorProfile.user.id,
          order_id: order_id,
          title: 'New Order',
          body: `You have received a new order #${order.order_number}.`,
          type: 'NEW_ORDER',
        },
      });

      // Auto-reject is scheduled once in OrdersService (job id auto-reject:<orderId>).
      // Do not enqueue here — duplicate jobs used a legacy id and were not cancelled on accept.

      this.logger.log(`Order ${order_id} dispatched to vendor ${vendor_profile_id}. Auto-reject scheduled.`);
    } catch (error) {
      this.logger.error(`Failed to dispatch order ${order_id}: ${error.message}`, error.stack);
      throw error;
    }
  }
}
