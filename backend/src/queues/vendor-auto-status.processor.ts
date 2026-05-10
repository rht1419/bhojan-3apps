import { Processor, Process } from '@nestjs/bull';
import { InjectQueue } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import type { Queue } from 'bull';
import { AppType } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service.js';
import { VendorGateway } from '../vendor/gateways/vendor.gateway.js';
import { OrdersGateway } from '../orders/gateways/orders.gateway.js';
import { FcmService } from '../notifications/fcm.service.js';
import { NotificationsService } from '../notifications/notifications.service.js';

export interface VendorAutoStatusJob {
  type: 'AUTO_REJECT' | 'PAUSE_RESUME';
  order_id?: string;
  vendor_profile_id?: string;
}

@Processor('vendor-auto-status')
export class VendorAutoStatusProcessor {
  private readonly logger = new Logger(VendorAutoStatusProcessor.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly ordersGateway: OrdersGateway,
    private readonly vendorGateway: VendorGateway,
    private readonly fcmService: FcmService,
    private readonly notificationsService: NotificationsService,
    @InjectQueue('refund-processing') private readonly refundQueue: Queue,
  ) {}

  @Process('auto-status')
  async handle(job: Job<VendorAutoStatusJob>): Promise<void> {
    if (job.data.type === 'AUTO_REJECT') {
      const orderId = job.data.order_id;
      if (!orderId) return;
      const order = await this.prisma.order.findUnique({
        where: { id: orderId },
        select: {
          id: true,
          order_number: true,
          status: true,
          user_id: true,
          vendor_id: true,
          total_amount: true,
          payment_status: true,
        },
      });
      if (!order || order.status !== 'PLACED') return;

      await this.prisma.order.update({
        where: { id: orderId },
        data: {
          status: 'REJECTED',
          reject_reason: 'Auto-rejected: vendor did not respond in time',
        },
      });
      await this.prisma.orderStatusHistory.create({
        data: {
          order_id: orderId,
          from_status: 'PLACED',
          to_status: 'REJECTED',
          changed_by_role: 'SYSTEM',
        },
      });
      await this.prisma.notificationLog.create({
        data: {
          user_id: order.user_id,
          order_id: orderId,
          title: 'Order Not Accepted',
          body: 'Your order could not be accepted by the vendor. A refund will be processed shortly.',
          type: 'ORDER_AUTO_REJECTED',
          data: { deep_link: `/orders/${orderId}/track` },
        },
      });

      this.vendorGateway.emitOrderStatusChanged(order.vendor_id, {
        order_id: orderId,
        order_number: order.order_number,
        status: 'REJECTED',
      });

      const prefs = await this.notificationsService.getPushPreferenceFlags(order.user_id);
      const userTokens = (
        await this.prisma.deviceToken.findMany({
          where: { user_id: order.user_id, app_type: AppType.USER },
          select: { fcm_token: true },
        })
      ).map((t) => t.fcm_token);
      if (userTokens.length > 0 && prefs.push_order_updates) {
        await this.fcmService.sendToTokens(userTokens, {
          title: 'Order Not Accepted',
          body: 'Your order could not be accepted in time. A refund will be processed if applicable.',
          data: {
            order_id: orderId,
            type: 'ORDER_AUTO_REJECTED',
            deep_link: `/orders/${orderId}/track`,
          },
        });
      }

      const refund = await this.prisma.refund.create({
        data: {
          order_id: orderId,
          amount: order.total_amount,
          reason: 'Auto-rejected: vendor did not respond in time',
          initiated_by: 'SYSTEM',
          requested_by: order.user_id,
          status: 'PENDING',
        },
      });

      await this.refundQueue.add('process-refund', {
        refund_id: refund.id,
      });

      this.ordersGateway.emitOrderRejected(orderId, {
        order_id: orderId,
        status: 'REJECTED',
        reject_reason: 'Auto-rejected: vendor did not respond in time',
        refund_initiated: order.payment_status === 'PAID',
      });
      this.ordersGateway.emitMyOrdersRefresh(order.user_id);
      this.logger.log(`Auto-rejected order ${orderId} (vendor timeout)`);
    } else if (job.data.type === 'PAUSE_RESUME') {
      const vendorProfileId = job.data.vendor_profile_id;
      if (!vendorProfileId) return;
      const settings = await this.prisma.vendorSettings.findUnique({
        where: { vendor_id: vendorProfileId },
      });
      if (!settings) return;

      await this.prisma.vendorProfile.update({
        where: { id: vendorProfileId },
        data: { accepts_orders: true },
      });
      this.logger.log(`Auto-resumed vendor ${vendorProfileId}`);
    }
  }
}
