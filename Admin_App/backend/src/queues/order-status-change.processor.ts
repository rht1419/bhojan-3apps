import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { Prisma } from '@prisma/client';
import { OrderStatus } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service.js';
import { FcmService } from '../notifications/fcm.service.js';
import { NotificationsService } from '../notifications/notifications.service.js';
import { OrdersGateway } from '../orders/gateways/orders.gateway.js';
import { VendorGateway } from '../vendor/gateways/vendor.gateway.js';

export interface OrderStatusChangeJob {
  order_id: string;
  status: OrderStatus | 'ETA_UPDATE';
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
    private readonly notificationsService: NotificationsService,
    private readonly ordersGateway: OrdersGateway,
    private readonly vendorGateway: VendorGateway,
  ) {}

  @Process('status-change')
  async handle(job: Job<OrderStatusChangeJob>): Promise<void> {
    const { order_id, status, user_id, reason, eta_mins, changed_by_role } = job.data;

    this.logger.log(`Processing status change for order ${order_id} to ${status}`);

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

    // Build notification content for every status
    let title = 'Order Update';
    let body = `Your order #${order.order_number} has been updated.`;

    if (status === 'ETA_UPDATE') {
      title = 'ETA Updated';
      body = `Your order #${order.order_number} is now ready in ~${eta_mins ?? '?'} min.`;
    } else if (status === 'ACCEPTED') {
      title = 'Order Accepted! 🎉';
      body = `Your order #${order.order_number} was accepted. Estimated ready in ${eta_mins ?? '?'} mins.`;
    } else if (status === 'PREPARING') {
      title = 'Your Food is Being Prepared 👨🍳';
      body = `The kitchen is working on your order #${order.order_number}.`;
    } else if (status === 'READY') {
      title = 'Order Ready! 🍽️';
      body = `Your order #${order.order_number} is ready for pickup!`;
    } else if (status === 'COMPLETED') {
      title = 'Order Completed ✅';
      body = `Enjoy your meal! Your order #${order.order_number} is complete.`;
    } else if (status === 'REJECTED') {
      title = 'Order Rejected';
      body = `Your order #${order.order_number} was rejected. Reason: ${reason ?? 'N/A'}`;
    } else if (status === 'CANCELLED') {
      title = 'Order Cancelled';
      body = `Your order #${order.order_number} was cancelled.${reason ? ` Reason: ${reason}` : ''}`;
    }

    // ETA_UPDATE: VendorOrdersService already writes NotificationLog type ETA_UPDATE — skip duplicate.
    if (status !== 'ETA_UPDATE') {
      await this.prisma.notificationLog.create({
        data: {
          user_id,
          order_id,
          title,
          body,
          type: 'ORDER_STATUS',
          data: { deep_link: `/orders/${order_id}/track` },
        },
      });
    }

    const prefs = await this.notificationsService.getPushPreferenceFlags(user_id);
    const userTokens = order.user.device_tokens.map((t) => t.fcm_token);
    if (userTokens.length > 0 && prefs.push_order_updates) {
      // Terminal statuses cancel the sticky/progress notification on the
      // device; non-terminal ones evolve the same notification via `tag`.
      const terminalStatuses: Array<typeof status> = [
        'COMPLETED',
        'CANCELLED',
        'REJECTED',
      ];
      const isTerminal = terminalStatuses.includes(status as never);

      await this.fcmService.sendToTokens(userTokens, {
        title,
        body,
        data: {
          order_id,
          status: String(status),
          order_number: order.order_number,
          is_terminal: isTerminal ? 'true' : 'false',
          type: status === 'ETA_UPDATE' ? 'ETA_UPDATE' : 'ORDER_STATUS_UPDATE',
          deep_link: `/orders/${order_id}/track`,
          ...(eta_mins != null ? { eta_mins: String(eta_mins) } : {}),
        },
        android: {
          tag: `order:${order_id}`,
          channelId: 'bhojan_order_progress',
          notificationPriority: 'PRIORITY_MAX',
        },
      });
    }

    this.ordersGateway.emitMyOrdersRefresh(user_id);

    // Admin cancellation: also notify the vendor
    if (status === 'CANCELLED' && changed_by_role === 'ADMIN') {
      const vendorTokens = await this.prisma.deviceToken.findMany({
        where: { user_id: order.vendor.user_id, app_type: 'VENDOR' },
      });

      if (vendorTokens.length > 0) {
        const vendorTitle = 'Order Cancelled by Admin';
        const vendorBody = `Order #${order.order_number} has been cancelled by an administrator.`;
        await this.fcmService.sendToTokens(
          vendorTokens.map((t) => t.fcm_token),
          {
            title: vendorTitle,
            body: vendorBody,
            data: {
              order_id,
              status,
              order_number: order.order_number,
              is_terminal: 'true',
              type: 'ORDER_CANCELLED_ADMIN',
              deep_link: `/vendor/orders/${order_id}`,
            },
            android: {
              tag: `order:${order_id}`,
              channelId: 'bhojan_order_progress',
              notificationPriority: 'PRIORITY_MAX',
            },
          },
        );
      }

      this.vendorGateway.emitOrderCancelled(order.vendor_id, {
        order_id,
        order_number: order.order_number,
        cancel_reason: reason ?? 'Cancelled by Admin',
      });
    }
  }
}
