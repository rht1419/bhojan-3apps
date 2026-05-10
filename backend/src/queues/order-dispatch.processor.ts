import { Processor, Process } from '@nestjs/bull';
import { InjectQueue } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import type { Queue } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { VendorGateway } from '../vendor/gateways/vendor.gateway.js';
import { FcmService } from '../notifications/fcm.service.js';
import { OrdersGateway } from '../orders/gateways/orders.gateway.js';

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
    private readonly ordersGateway: OrdersGateway,
    @InjectQueue('vendor-auto-status') private readonly autoStatusQueue: Queue,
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

      this.vendorGateway.emitNewOrder(vendor_profile_id, {
        id: order.id,
        order_id: order.id,
        order_number: order.order_number,
        status: order.status,
        type: order.type,
        delivery_type: order.delivery_type,
        delivery_address: order.delivery_address,
        is_priority: order.is_priority,
        eta_minutes: order.eta_minutes,
        scheduled_for: order.scheduled_for,
        placed_at: order.placed_at,
        total_amount: order.total_amount,
        notes: order.notes,
        user: order.user ? { full_name: order.user.full_name } : null,
        items: (order.items ?? []).map((item: any) => ({
          id: item.id,
          name: item.name,
          quantity: item.quantity,
          unit_price: item.unit_price,
          subtotal: item.subtotal,
          addons: Array.isArray(item.addons) ? item.addons : [],
          notes: item.notes ?? null,
          variant: null,
        })),
      });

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

      await this.prisma.notificationLog.create({
        data: {
          user_id: vendorProfile.user.id,
          order_id: order_id,
          title: 'New Order',
          body: `You have received a new order #${order.order_number}.`,
          type: 'NEW_ORDER',
        },
      });

      await this.autoStatusQueue.add(
        'auto-status',
        {
          type: 'AUTO_REJECT',
          order_id: order_id,
        },
        { delay: 30 * 60 * 1000, jobId: `auto-reject-${order_id}` },
      );

      this.ordersGateway.emitMyOrdersRefresh(order.user_id);

      this.logger.log(`Order ${order_id} dispatched to vendor ${vendor_profile_id}. Auto-reject scheduled.`);
    } catch (error) {
      this.logger.error(`Failed to dispatch order ${order_id}: ${error.message}`, error.stack);
      throw error;
    }
  }
}
