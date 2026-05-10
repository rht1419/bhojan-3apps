import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { VendorGateway } from '../vendor/gateways/vendor.gateway.js';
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
    private readonly vendorGateway: VendorGateway,
    private readonly fcmService: FcmService,
  ) {}

  @Process('dispatch')
  async handle(job: Job<OrderDispatchJob>): Promise<void> {
    const { order_id, vendor_profile_id } = job.data;

    try {
      // 1. Fetch order with items and user info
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

      // 2. Fetch vendor user and their device tokens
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

      // 3. Emit newOrder event via VendorGateway
      this.vendorGateway.emitNewOrder(vendor_profile_id, order);

      // 4. Send FCM push to vendor device tokens
      const fcmTokens = vendorProfile.user.device_tokens
        .filter((t) => t.app_type === 'VENDOR')
        .map((t) => t.fcm_token);

      if (fcmTokens.length > 0) {
        await this.fcmService.sendToTokens(fcmTokens, {
          title: 'New Order Received',
          body: `Order #${order.order_number} has been placed.`,
          data: { order_id, type: 'NEW_ORDER' },
        });
      }

      // 5. Create notification log for vendor
      await this.prisma.notificationLog.create({
        data: {
          user_id: vendorProfile.user.id,
          order_id: order_id,
          title: 'New Order',
          body: `You have received a new order #${order.order_number}.`,
          type: 'NEW_ORDER',
        },
      });

      this.logger.log(`Order ${order_id} dispatched to vendor ${vendor_profile_id}.`);
    } catch (error) {
      this.logger.error(`Failed to dispatch order ${order_id}: ${error.message}`, error.stack);
      throw error;
    }
  }
}
