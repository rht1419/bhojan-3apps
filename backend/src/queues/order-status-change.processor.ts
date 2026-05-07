import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { Prisma } from '@prisma/client';
import { OrderStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service.js';
import { FcmService } from '../notifications/fcm.service.js';
import { OrdersGateway } from '../orders/gateways/orders.gateway.js';
import { VendorGateway } from '../vendor/gateways/vendor.gateway.js';

export interface OrderStatusChangeJob {
  order_id: string;
  status: OrderStatus;
  user_id: string;
  reason?: string;
  eta_mins?: number;
  changed_by_role?: string;
}

type OrderWithRelations = Prisma.OrderGetPayload<{
  include: {
    user: { include: { device_tokens: true } };
    vendor: true;
  };
}>;

@Processor('order-status-change')
export class OrderStatusChangeProcessor {
  private readonly logger = new Logger(OrderStatusChangeProcessor.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly fcmService: FcmService,
    private readonly ordersGateway: OrdersGateway,
    private readonly vendorGateway: VendorGateway,
  ) {}

  @Process('status-change')
  async handle(job: Job<OrderStatusChangeJob>): Promise<void> {
    const { order_id, status, user_id, reason, eta_mins, changed_by_role } = job.data;

    this.logger.log(`Processing status change for order ${order_id} to ${status}`);

    // 1. Fetch Order with User Device Tokens and Vendor
    const order = (await this.prisma.order.findUnique({
      where: { id: order_id },
      include: {
        user: {
          include: {
            device_tokens: {
              where: { app_type: 'USER' },
            },
          },
        },
        vendor: true,
      },
    })) as OrderWithRelations | null;

    if (!order) {
      this.logger.error(`Order ${order_id} not found for status change processing`);
      return;
    }

    // 2. Prepare FCM Payload for User
    const userTokens = order.user.device_tokens.map((t) => t.fcm_token);
    if (userTokens.length > 0) {
      let title = 'Order Update';
      let body = `Your order #${order.order_number} is now ${status.toLowerCase()}.`;

      if (status === 'ACCEPTED') {
        title = 'Order Accepted';
        body = `Your order #${order.order_number} has been accepted. Estimated time: ${eta_mins} mins.`;
      } else if (status === 'REJECTED') {
        title = 'Order Rejected';
        body = `Your order #${order.order_number} was rejected. Reason: ${reason || 'N/A'}`;
      } else if (status === 'READY') {
        title = 'Order Ready';
        body = `Your order #${order.order_number} is ready for pickup!`;
      } else if (status === 'COMPLETED') {
        title = 'Order Completed';
        body = `Enjoy your meal! Your order #${order.order_number} is completed.`;
      } else if (status === 'CANCELLED') {
        title = 'Order Cancelled';
        body = `Your order #${order.order_number} was cancelled. ${reason ? `Reason: ${reason}` : ''}`;
      }

      await this.fcmService.sendToTokens(userTokens, {
        title,
        body,
        data: {
          order_id,
          status,
          type: 'ORDER_STATUS_UPDATE',
        },
      });

      // Log Notification (no metadata field in schema)
      await this.prisma.notificationLog.create({
        data: {
          user_id,
          order_id,
          title,
          body,
          type: 'ORDER_STATUS',
        },
      });
    }

    // 3. Special Case: Admin Cancellation notifies Vendor too
    if (status === 'CANCELLED' && changed_by_role === 'ADMIN') {
      const vendorTokens = await this.prisma.deviceToken.findMany({
        where: { user_id: order.vendor.user_id, app_type: 'VENDOR' },
      });

      if (vendorTokens.length > 0) {
        const vendorTokenList = vendorTokens.map((t) => t.fcm_token);
        const title = 'Order Cancelled by Admin';
        const body = `Order #${order.order_number} has been cancelled by an administrator.`;

        await this.fcmService.sendToTokens(vendorTokenList, {
          title,
          body,
          data: {
            order_id,
            status,
            type: 'ORDER_CANCELLED_ADMIN',
          },
        });

        // Also emit to vendor gateway
        this.vendorGateway.emitOrderCancelled(order.vendor_id, {
          order_id,
          order_number: order.order_number,
          cancel_reason: reason || 'Cancelled by Admin',
        });
      }
    }
  }
}
