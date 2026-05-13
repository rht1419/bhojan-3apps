import {
  Injectable,
  BadRequestException,
  NotFoundException,
  ForbiddenException,
  Inject,
  forwardRef,
  Logger,
} from '@nestjs/common';
import { InjectQueue } from '@nestjs/bull';
import type { Queue } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { RedisService } from '../redis/redis.service.js';
import { OrdersGateway } from './gateways/orders.gateway.js';
import { RatingsService } from '../ratings/services/ratings.service.js';
import { PlaceOrderDto } from './dto/place-order.dto.js';
import { EditOrderDto } from './dto/edit-order.dto.js';
import { CancelOrderDto } from './dto/cancel-order.dto.js';
import { RateOrderDto } from './dto/rate-order.dto.js';
import { Prisma } from '@prisma/client';
import { VendorGateway } from '../vendor/gateways/vendor.gateway.js';
import { autoRejectJobId, orderAutoRejectDelayMs } from '../common/order-auto-reject.js';

@Injectable()
export class OrdersService {
  private readonly logger = new Logger(OrdersService.name);
  // #region agent log
  private debugLog(hypothesisId: string, message: string, data: Record<string, unknown> = {}) {
    fetch('http://127.0.0.1:7553/ingest/b6478067-37c7-4bb5-a9c3-dc36a519c469', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Debug-Session-Id': '5d9a04' },
      body: JSON.stringify({
        sessionId: '5d9a04',
        runId: 'vendor-live-order-initial',
        hypothesisId,
        location: 'backend/src/orders/orders.service.ts',
        message,
        data,
        timestamp: Date.now(),
      }),
    }).catch(() => {});
  }
  // #endregion

  /** Push new order to vendor room + refresh user "My orders" — must not depend on Bull workers. */
  private async emitPlacedOrderRealtime(orderId: string): Promise<void> {
    // #region agent log
    this.debugLog('H1', 'emitPlacedOrderRealtime started', { orderId });
    // #endregion
    const full = await this.prisma.order.findUnique({
      where: { id: orderId },
      include: {
        items: true,
        user: { select: { full_name: true } },
      },
    });
    if (!full) {
      // #region agent log
      this.debugLog('H1', 'emitPlacedOrderRealtime order lookup missing', { orderId });
      // #endregion
      return;
    }
    // #region agent log
    this.debugLog('H1', 'emitPlacedOrderRealtime found order and vendor', {
      orderId: full.id,
      vendorId: full.vendor_id,
      userId: full.user_id,
      status: full.status,
    });
    // #endregion

    this.logger.log(`[realtime] emitting new_order for order ${orderId} to vendor:${full.vendor_id}`);
    this.vendorGateway.emitNewOrder(full.vendor_id, {
      id: full.id,
      order_id: full.id,
      order_number: full.order_number,
      status: full.status,
      type: full.type,
      delivery_type: full.delivery_type,
      delivery_address: full.delivery_address,
      is_priority: full.is_priority,
      eta_minutes: full.eta_minutes,
      eta_mins: full.eta_minutes,
      scheduled_for: full.scheduled_for,
      placed_at: full.placed_at,
      total_amount: Number(full.total_amount),
      notes: full.notes,
      user: full.user ? { full_name: full.user.full_name } : null,
      items: (full.items ?? []).map((item) => ({
        id: item.id,
        name: item.name,
        quantity: item.quantity,
        unit_price: Number(item.unit_price),
        subtotal: Number(item.subtotal),
        addons: Array.isArray(item.addons as unknown) ? (item.addons as unknown[]) : [],
        notes: item.notes ?? null,
        variant: null,
      })),
    });

    this.ordersGateway.emitMyOrdersRefresh(full.user_id);
    // #region agent log
    this.debugLog('H1', 'emitPlacedOrderRealtime finished emits', {
      orderId: full.id,
      vendorId: full.vendor_id,
    });
    // #endregion
  }

  constructor(
    private readonly prisma: PrismaService,
    private readonly redis: RedisService,
    private readonly ordersGateway: OrdersGateway,
    @Inject(forwardRef(() => VendorGateway))
    private readonly vendorGateway: VendorGateway,
    private readonly ratingsService: RatingsService,
    @InjectQueue('order-dispatch') private readonly dispatchQueue: Queue,
    @InjectQueue('communication-email') private readonly emailQueue: Queue,
    @InjectQueue('refund-processing') private readonly refundQueue: Queue,
    @InjectQueue('vendor-auto-status') private readonly autoStatusQueue: Queue,
  ) {}

  async placeOrder(userId: string, dto: PlaceOrderDto) {
    const order = await this.prisma.$transaction(async (tx) => {
      // 1. Validate CartSession ACTIVE + belongs to user
      const cart = await tx.cartSession.findUnique({
        where: { id: dto.cart_session_id },
        include: { items: true, abandonment_job: true },
      });

      if (!cart || cart.user_id !== userId || cart.status !== 'ACTIVE') {
        throw new BadRequestException('Invalid or expired cart session');
      }
      if (cart.items.length === 0) {
        throw new BadRequestException('Cart is empty');
      }

      // Capacity check
      const vendorProfile = await tx.vendorProfile.findUnique({
        where: { id: cart.vendor_id },
        include: { settings: true },
      });

      if (!vendorProfile?.accepts_orders) {
        throw new BadRequestException({
          code: 'VENDOR_PAUSED',
          message: 'This vendor is not accepting orders right now.',
        });
      }

      const limits = vendorProfile.settings?.order_limits as Record<string, any> | null;
      if (limits?.pause_until) {
        const pauseUntil = new Date(limits.pause_until as string);
        if (pauseUntil > new Date()) {
          throw new BadRequestException({
            code: 'VENDOR_PAUSED',
            message: 'This vendor is not accepting orders right now.',
          });
        }
      }

      const maxParallel: number =
        ((limits?.concurrent_max ?? limits?.max_parallel_preparing ?? limits?.max_orders_per_hour) as number | undefined) ?? 50;
      const activeCount = await tx.order.count({
        where: {
          vendor_id: cart.vendor_id,
          status: { in: ['PLACED', 'ACCEPTED', 'PREPARING'] },
        },
      });
      if (activeCount >= maxParallel) {
        throw new BadRequestException({
          code: 'SLOT_FULL',
          message: "This vendor's order slots are full. Please try again in a few minutes.",
        });
      }

      // 2. Re-validate item availability
      let subtotal = 0;
      const orderItemsInput: any[] = [];

      for (const item of cart.items) {
        const menuItem = await tx.menuItem.findUnique({ where: { id: item.item_id } });
        if (!menuItem || !menuItem.is_active || !menuItem.is_available) {
          throw new BadRequestException(`Item ${item.item_id} is no longer available`);
        }
        
        let variantPriceDelta = 0;
        if (item.variant_id) {
          const variant = await tx.itemVariant.findUnique({ where: { id: item.variant_id } });
          if (variant) {
            variantPriceDelta = Number(variant.price_delta);
          }
        }
        
        const currentPrice = Number(menuItem.base_price) + variantPriceDelta;
        const itemSubtotal = currentPrice * item.quantity;
        subtotal += itemSubtotal;

        orderItemsInput.push({
          item_id: item.item_id,
          variant_id: item.variant_id,
          name: menuItem.name,
          unit_price: currentPrice,
          quantity: item.quantity,
          subtotal: itemSubtotal,
          addons: item.addons || undefined,
          notes: (item as any).notes ?? undefined,
        });
      }

      // 3. Compute subtotal → tax → discount → subsidy → total
      const tax_amount = subtotal * 0.05; // Dummy 5% tax
      const discount_amount = 0;
      const subsidy_amount = 0;
      const total_amount = subtotal + tax_amount - discount_amount - subsidy_amount;

      const wallet_amount_used = dto.wallet_amount || 0;
      if (wallet_amount_used > total_amount) {
        throw new BadRequestException('Wallet amount cannot exceed total amount');
      }

      // 6. Debit UserWallet if WALLET/SPLIT
      if (wallet_amount_used > 0) {
        const wallet = await tx.userWallet.findUnique({ where: { user_id: userId } });
        if (!wallet || Number(wallet.balance) < wallet_amount_used) {
          throw new BadRequestException('Insufficient wallet balance');
        }
        await tx.userWallet.update({
          where: { id: wallet.id },
          data: { balance: { decrement: wallet_amount_used } },
        });
      }

      // 4. Create Order + OrderItems + OrderStatusHistory
      const orderNumber = `ORD-${Date.now()}-${Math.floor(Math.random() * 1000)}`;
      
      const newOrder = await tx.order.create({
        data: {
          order_number: orderNumber,
          user_id: userId,
          vendor_id: cart.vendor_id,
          tenant_id: cart.tenant_id,
          cart_id: cart.id,
          type: (dto.order_type as any) || 'INSTANT',
          status: 'PLACED',
          delivery_type: dto.delivery_type,
          delivery_address: dto.delivery_address,
          subtotal,
          tax_amount,
          discount_amount,
          subsidy_amount,
          total_amount,
          payment_status: (wallet_amount_used === total_amount) ? 'PAID' : 'PENDING',
          payment_method: dto.payment_method,
          wallet_amount_used,
          notes: dto.notes ?? undefined,
          scheduled_for: dto.scheduled_for ? new Date(dto.scheduled_for) : undefined,
          items: {
            create: orderItemsInput
          },
          status_history: {
            create: {
              to_status: 'PLACED',
              changed_by: userId,
              changed_by_role: 'USER',
            }
          }
        },
        include: { items: true, status_history: true }
      });

      // 5. Mark CartSession CHECKED_OUT, cancel abandonment job
      await tx.cartSession.update({
        where: { id: cart.id },
        data: { status: 'CHECKED_OUT' },
      });

      if (cart.abandonment_job) {
        await tx.cartAbandonmentJob.delete({ where: { id: cart.abandonment_job.id } });
      }

      if (wallet_amount_used > 0) {
        const wallet = await tx.userWallet.findUnique({ where: { user_id: userId } });
        await tx.walletTransaction.create({
          data: {
            wallet_id: wallet!.id,
            order_id: newOrder.id,
            amount: wallet_amount_used,
            type: 'DEBIT',
            note: `Used for order ${newOrder.order_number}`
          }
        });
      }

      return newOrder;
    });

    // 8. Enqueue order-dispatch (FCM + notification log). Realtime sockets run even if Redis enqueue fails.
    try {
      await this.dispatchQueue.add('dispatch', {
        order_id: order.id,
        vendor_profile_id: order.vendor_id,
      });
    } catch {
      /* Redis/Bull unavailable — FCM skipped; sockets still notify below */
    }

    try {
      await this.emitPlacedOrderRealtime(order.id);
    } catch (err) {
      this.logger.error(`[placeOrder] realtime emit failed for ${order.id}: ${(err as Error).message}`);
    }

    try {
      await this.redis.keys(`vendor_orders:v3:${order.vendor_id}:*`).then(keys => {
        if (keys.length) this.redis.del(...keys);
      });
    } catch {
      /* Redis unavailable — vendor cache will expire naturally */
    }

    try {
      const rejectDelay = orderAutoRejectDelayMs();
      await this.autoStatusQueue.add(
        'auto-status',
        { type: 'AUTO_REJECT', order_id: order.id },
        {
          delay: rejectDelay,
          jobId: autoRejectJobId(order.id),
          attempts: 1,
          removeOnComplete: true,
        },
      );
    } catch (err) {
      this.logger.error(`[placeOrder] autoStatusQueue.add failed for ${order.id}: ${(err as Error).message}`);
    }

    try {
      const user = await this.prisma.user.findUnique({ where: { id: userId } });
      if (user?.email) {
        await this.emailQueue.add('send-email', {
          to: user.email,
          template: 'ORDER_CONFIRMATION',
          variables: {
            order_number: order.order_number,
            total_amount: order.total_amount.toString(),
            user_name: user.full_name || 'Valued Customer',
          },
        });
      }
    } catch {
      /* Email queue unavailable — confirmation email skipped */
    }

    return order;
  }

  // Exposed for recurring-orders processor (Nandan)
  async createOrder(payload: {
    user_id: string;
    vendor_id: string;
    tenant_id: string;
    cart_snapshot: unknown;
    recurring_order_id: string;
    delivery_type: string;
    delivery_address: string | null;
    slot_id: string | null;
    items: Array<{
      item_id: string;
      variant_id?: string;
      quantity: number;
      unit_price: number;
      subtotal: number;
      addons?: unknown;
    }>;
    notes: unknown;
  }) {
    const orderNumber = `ORD-${Date.now()}-${Math.floor(Math.random() * 1000)}`;
    const subtotal = payload.items.reduce((sum, item) => sum + Number(item.subtotal || 0), 0);
    const menuItems = await this.prisma.menuItem.findMany({
      where: { id: { in: payload.items.map((item) => item.item_id) } },
      select: { id: true, name: true },
    });
    const nameByItemId = new Map(menuItems.map((item) => [item.id, item.name]));

    const order = await this.prisma.order.create({
      data: {
        order_number: orderNumber,
        user_id: payload.user_id,
        vendor_id: payload.vendor_id,
        tenant_id: payload.tenant_id,
        slot_id: payload.slot_id,
        recurring_order_id: payload.recurring_order_id,
        type: 'RECURRING',
        status: 'PLACED',
        payment_status: 'PENDING',
        delivery_type: payload.delivery_type as any,
        delivery_address: payload.delivery_address,
        subtotal,
        total_amount: subtotal,
        notes:
          payload.notes !== undefined && payload.notes !== null
            ? (payload.notes as Prisma.InputJsonValue)
            : undefined,
        items: {
          createMany: {
            data: payload.items.map((item) => ({
              item_id: item.item_id,
              variant_id: item.variant_id,
              name: nameByItemId.get(item.item_id) ?? item.item_id,
              unit_price: item.unit_price,
              quantity: item.quantity,
              subtotal: item.subtotal,
              addons:
                item.addons === undefined
                  ? undefined
                  : (item.addons as Prisma.InputJsonValue | Prisma.NullableJsonNullValueInput),
            })),
          },
        },
        status_history: {
          create: {
            from_status: null,
            to_status: 'PLACED',
            changed_by_role: 'SYSTEM',
          },
        },
      },
      include: { items: true, status_history: true }
    });

    try {
      await this.dispatchQueue.add('dispatch', {
        order_id: order.id,
        vendor_profile_id: order.vendor_id,
      });
    } catch {
      /* Redis/Bull unavailable */
    }

    try {
      await this.emitPlacedOrderRealtime(order.id);
    } catch (err) {
      this.logger.error(`[createOrder] realtime emit failed for ${order.id}: ${(err as Error).message}`);
    }
    try {
      await this.redis.keys(`vendor_orders:v3:${order.vendor_id}:*`).then(keys => {
        if (keys.length) this.redis.del(...keys);
      });
    } catch { /* Redis unavailable */ }

    try {
      const rejectDelayRecurring = orderAutoRejectDelayMs();
      await this.autoStatusQueue.add(
        'auto-status',
        { type: 'AUTO_REJECT', order_id: order.id },
        {
          delay: rejectDelayRecurring,
          jobId: autoRejectJobId(order.id),
          attempts: 1,
          removeOnComplete: true,
        },
      );
    } catch (err) {
      this.logger.error(`[createOrder] autoStatusQueue.add failed for ${order.id}: ${(err as Error).message}`);
    }

    return order;
  }

  async listOrders(userId: string, query: any) {
    // EP-109
    const { status, limit = 10, offset = 0 } = query;
    const where: any = { user_id: userId };
    if (status) {
      where.status = status;
    }

    return this.prisma.order.findMany({
      where,
      take: Number(limit),
      skip: Number(offset),
      orderBy: { placed_at: 'desc' },
      include: { items: true, vendor: { select: { business_name: true, logo_url: true } } }
    });
  }

  async getOrder(userId: string, id: string) {
    // EP-110
    const order = await this.prisma.order.findUnique({
      where: { id },
      include: { items: true, status_history: true, vendor: { select: { business_name: true, logo_url: true } } }
    });

    if (!order) {
      throw new NotFoundException('Order not found');
    }
    if (order.user_id !== userId) {
      throw new ForbiddenException('Access denied');
    }

    return order;
  }

  async editOrder(userId: string, id: string, dto: EditOrderDto) {
    // EP-111
    const vendorId = await this.prisma.$transaction(async (tx) => {
      const order = await tx.order.findUnique({
        where: { id },
        include: { items: true }
      });

      if (!order) throw new NotFoundException('Order not found');
      if (order.user_id !== userId) throw new ForbiddenException('Access denied');
      if (order.status !== 'PLACED') throw new BadRequestException('Order can only be edited in PLACED status');

      // Simple stub logic for edit order
      // We would normally compute the diff, update order items, and adjust totals here.
      // 1. Create OrderEditHistory snapshot
      await tx.orderEditHistory.create({
        data: {
          order_id: id,
          old_items: JSON.stringify(order.items),
          new_items: JSON.stringify(dto),
          edited_by: userId,
          edited_by_role: 'USER',
          reason: 'User edit',
        }
      });
      
      // Update order note or items as per dto...
      // (Full reconciliation logic left simple for now based on DTO)

      return order.vendor_id;
    });

    const meta = await this.prisma.order.findUnique({
      where: { id },
      select: { order_number: true },
    });
    this.vendorGateway.emitOrderEdited(vendorId, {
      order_id: id,
      order_number: meta?.order_number ?? id,
    });
    this.ordersGateway.emitOrderEdited(id, { order_id: id });

    return { message: 'Order edited successfully', orderId: id };
  }

  async cancelOrder(userId: string, id: string, dto: CancelOrderDto) {
    // EP-112
    const cancelledOrder = await this.prisma.$transaction(async (tx) => {
      const cancelReason =
        dto.reason && dto.reason.trim().length >= 3
          ? dto.reason.trim()
          : 'Cancelled by user';

      const order = await tx.order.findUnique({ where: { id } });

      if (!order) throw new NotFoundException('Order not found');
      if (order.user_id !== userId) throw new ForbiddenException('Access denied');
      // User may cancel only before the kitchen starts work (not preparing / ready / done).
      if (order.status !== 'PLACED' && order.status !== 'ACCEPTED') {
        throw new BadRequestException(
          'Order can only be cancelled before the kitchen starts preparing it.',
        );
      }

      const cancelledOrder = await tx.order.update({
        where: { id },
        data: {
          status: 'CANCELLED',
          cancel_reason: cancelReason,
          cancelled_by: userId,
          cancelled_by_role: 'USER',
          cancelled_at: new Date(),
          status_history: {
            create: {
              from_status: order.status,
              to_status: 'CANCELLED',
              changed_by: userId,
              changed_by_role: 'USER',
            }
          }
        }
      });

      // Create Refund + enqueue refund-processing if paid
      if (order.payment_status === 'PAID') {
        const refund = await tx.refund.create({
          data: {
            order_id: id,
            amount: order.total_amount,
            reason: cancelReason,
            status: 'PENDING',
            initiated_by: userId,
            requested_by: userId,
          }
        });
        await this.refundQueue.add('process-refund', { refund_id: refund.id });
      } else if (Number(order.wallet_amount_used) > 0) {
        // Refund to wallet instantly if paid partially via wallet and payment_status is PENDING
        const wallet = await tx.userWallet.findUnique({ where: { user_id: userId } });
        if (wallet) {
          await tx.userWallet.update({
            where: { id: wallet.id },
            data: { balance: { increment: order.wallet_amount_used } }
          });
          await tx.walletTransaction.create({
            data: {
              wallet_id: wallet.id,
              order_id: id,
              amount: order.wallet_amount_used,
              type: 'REFUND',
              note: `Refund for cancelled order ${order.order_number}`
            }
          });
        }
      }

      return cancelledOrder;
    });

    this.vendorGateway.emitOrderCancelled(cancelledOrder.vendor_id, {
      order_id: id,
      order_number: cancelledOrder.order_number,
      cancel_reason: cancelledOrder.cancel_reason,
    });
    this.ordersGateway.emitOrderStatusUpdate(id, {
      order_id: id,
      status: 'CANCELLED',
      cancel_reason: cancelledOrder.cancel_reason,
    });
    this.ordersGateway.emitMyOrdersRefresh(userId);

    return cancelledOrder;
  }

  async trackOrder(userId: string, id: string) {
    // EP-113 — include vendor, line items, and delivery fields for consumer apps
    const order = await this.prisma.order.findUnique({
      where: { id },
      include: {
        vendor: { select: { id: true, business_name: true, logo_url: true } },
        items: {
          select: {
            id: true,
            item_id: true,
            name: true,
            unit_price: true,
            quantity: true,
            subtotal: true,
            addons: true,
          },
        },
        status_history: {
          orderBy: { changed_at: 'asc' },
        },
      },
    });

    if (!order) throw new NotFoundException('Order not found');
    if (order.user_id !== userId) {
      throw new ForbiddenException('Access denied');
    }

    return order;
  }

  async rateOrder(userId: string, id: string, dto: RateOrderDto) {
    // EP-114
    const order = await this.prisma.order.findUnique({ where: { id } });

    if (!order) throw new NotFoundException('Order not found');
    if (order.user_id !== userId) throw new ForbiddenException('Access denied');
    if (order.status !== 'COMPLETED') throw new BadRequestException('Only completed orders can be rated');

    const existingRating = await this.prisma.vendorRating.findUnique({
      where: { order_id: id }
    });

    if (existingRating) {
      throw new BadRequestException('Order has already been rated');
    }

    const rating = await this.prisma.vendorRating.create({
      data: {
        vendor_id: order.vendor_id,
        user_id: userId,
        order_id: id,
        rating: dto.rating,
        review: dto.review,
      }
    });

    await this.ratingsService.refreshCachesAfterRating(userId, order.vendor_id);

    return rating;
  }
}
