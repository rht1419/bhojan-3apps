import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { Cron, CronExpression } from '@nestjs/schedule';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';
import { ListVendorOrdersDto } from './dto/list-vendor-orders.dto.js';
import { UpdateOrderStatusDto } from './dto/update-order-status.dto.js';
import { EditVendorOrderDto } from './dto/edit-vendor-order.dto.js';
import { UpdateEtaDto } from './dto/update-eta.dto.js';
import { PriorityRespondDto } from './dto/priority-respond.dto.js';
import { BulkAcceptDto } from './dto/bulk-accept.dto.js';
import { BatchStatusDto } from './dto/batch-status.dto.js';
import { OrderStatus } from '@prisma/client';
import { InjectQueue } from '@nestjs/bull';
import type { Queue } from 'bull';
import { OrdersGateway } from '../../orders/gateways/orders.gateway.js';
import { VendorGateway } from '../gateways/vendor.gateway.js';
import { FcmService } from '../../notifications/fcm.service.js';
import { NotificationsService } from '../../notifications/notifications.service.js';
import {
  autoRejectJobId,
  legacyAutoRejectJobId,
} from '../../common/order-auto-reject.js';

@Injectable()
export class VendorOrdersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly redis: RedisService,
    @InjectQueue('order-status-change') private readonly statusQueue: Queue,
    @InjectQueue('refund-processing') private readonly refundQueue: Queue,
    @InjectQueue('vendor-auto-status') private readonly autoStatusQueue: Queue,
    private readonly ordersGateway: OrdersGateway,
    private readonly vendorGateway: VendorGateway,
    private readonly notificationsService: NotificationsService,
    private readonly fcmService: FcmService,
  ) {}

  private async getVendorProfile(userId: string) {
    const profile = await this.prisma.vendorProfile.findUnique({
      where: { user_id: userId },
    });
    if (!profile) {
      throw new ForbiddenException('Vendor profile not found');
    }
    return profile;
  }

  async listOrders(user: { sub: string }, query: ListVendorOrdersDto) {
    const vendor = await this.getVendorProfile(user.sub);
    const { status, type, from, to, page = 1, limit = 100, sort = 'desc' } = query;

    // v3: default list includes recent terminal orders (completed/cancelled/rejected) for history UI.
    const cacheKey = `vendor_orders:v3:${vendor.id}:${from || ''}:${to || ''}:${status?.join(',') || ''}:${type || ''}:${page}:${limit}:${sort}`;
    const cached = await this.redis.get(cacheKey);
    if (cached) {
      return JSON.parse(cached);
    }

    const ACTIVE_STATUSES = ['PLACED', 'ACCEPTED', 'PREPARING', 'READY'] as const;
    const TERMINAL_STATUSES = ['COMPLETED', 'CANCELLED', 'REJECTED'] as const;
    const whereClause: any = { vendor_id: vendor.id };

    if (status && status.length > 0) {
      whereClause.status = { in: status };
    } else {
      // Active pipeline + recent terminal orders (90d) so vendor "Completed" / history tabs populate without extra API params.
      const terminalSince = new Date();
      terminalSince.setDate(terminalSince.getDate() - 90);
      whereClause.OR = [
        { status: { in: [...ACTIVE_STATUSES] } },
        {
          status: { in: [...TERMINAL_STATUSES] },
          placed_at: { gte: terminalSince },
        },
      ];
    }
    if (type) {
      whereClause.type = type;
    }

    if (from || to) {
      whereClause.placed_at = {};
      if (from) whereClause.placed_at.gte = new Date(from);
      if (to) whereClause.placed_at.lte = new Date(to);
    }

    const [orders, total, summaryRaw] = await Promise.all([
      this.prisma.order.findMany({
        where: whereClause,
        skip: (page - 1) * limit,
        take: limit,
        orderBy: [{ is_priority: 'desc' }, { placed_at: sort as 'asc' | 'desc' }],
        include: {
          user: { select: { full_name: true } },
          _count: { select: { items: true } },
          items: {
            select: {
              id: true,
              name: true,
              quantity: true,
              unit_price: true,
              addons: true,
              notes: true,
              variant: { select: { name: true } },
            },
          },
        },
      }),
      this.prisma.order.count({ where: whereClause }),
      this.prisma.order.groupBy({
        by: ['status'],
        where: { vendor_id: vendor.id },
        _count: true,
      }),
    ]);

    const summary = {
      placed: summaryRaw.find(s => s.status === 'PLACED')?._count || 0,
      accepted: summaryRaw.find(s => s.status === 'ACCEPTED')?._count || 0,
      preparing: summaryRaw.find(s => s.status === 'PREPARING')?._count || 0,
      ready: summaryRaw.find(s => s.status === 'READY')?._count || 0,
    };

    const data = orders.map(o => ({
      order_id: o.id,
      order_number: o.order_number,
      status: o.status,
      type: o.type,
      delivery_type: o.delivery_type,
      delivery_address: o.delivery_address,
      user_name: o.user?.full_name,
      is_priority: o.is_priority,
      total_amount: o.total_amount,
      eta_mins: o.eta_minutes,
      item_count: (o as any)._count?.items || 0,
      placed_at: o.placed_at,
      notes: o.notes,
      items: o.items.map(item => ({
        id: item.id,
        name: item.name,
        quantity: item.quantity,
        unit_price: item.unit_price,
        variant_name: item.variant?.name ?? null,
        addons: Array.isArray(item.addons)
          ? (item.addons as { name?: string; price?: unknown }[]).map(a => ({
              name: a.name,
              price: a.price,
            }))
          : [],
        notes: item.notes ?? null,
      })),
    }));

    const result = { data, summary, total, page };
    await this.redis.set(cacheKey, JSON.stringify(result), 30);
    return result;
  }

  async getOrder(user: { sub: string }, id: string) {
    const vendor = await this.getVendorProfile(user.sub);
    const order = await this.prisma.order.findFirst({
      where: { id, vendor_id: vendor.id },
      include: {
        user: { select: { id: true, full_name: true, email: true } },
        items: {
          include: { variant: { select: { name: true } } }
        }
      }
    });

    if (!order) {
      throw new NotFoundException(`Order ${id} not found or doesn't belong to this vendor`);
    }

    return {
      order_id: order.id,
      order_number: order.order_number,
      status: order.status,
      type: order.type,
      delivery_type: order.delivery_type,
      delivery_address: order.delivery_address,
      user: order.user,
      is_priority: order.is_priority,
      priority_reason: order.priority_reason,
      notes: order.notes,
      total_amount: order.total_amount,
      payment_method: order.payment_method,
      payment_status: order.payment_status,
      items: order.items.map(item => ({
        order_item_id: item.id,
        name: item.name,
        variant_name: (item as any).variant?.name ?? null,
        quantity: item.quantity,
        unit_price: item.unit_price,
        subtotal: item.subtotal,
        addons: Array.isArray(item.addons) ? (item.addons as any[]).map((a: any) => ({ name: a.name, price: a.price })) : [],
        notes: (item as any).notes ?? null,
      })),
      placed_at: order.placed_at,
    };
  }

  async updateStatus(user: { sub: string }, id: string, dto: UpdateOrderStatusDto) {
    const vendor = await this.getVendorProfile(user.sub);
    const order = await this.prisma.order.findFirst({
      where: { id, vendor_id: vendor.id },
    });

    if (!order) {
      throw new NotFoundException(`Order ${id} not found or doesn't belong to this vendor`);
    }

    const { status, eta_mins, reason } = dto;
    const current = order.status;

    // Validate Transitions
    const validTransitions: Record<string, string[]> = {
      PLACED: ['ACCEPTED', 'REJECTED'],
      ACCEPTED: ['PREPARING', 'CANCELLED', 'COMPLETED'],
      PREPARING: ['READY'],
      READY: ['COMPLETED'],
    };

    if (!validTransitions[current]?.includes(status)) {
      throw new BadRequestException(`Invalid transition from ${current} to ${status}`);
    }

    if (status === 'ACCEPTED' && !eta_mins) {
      throw new BadRequestException(`eta_mins is required when accepting an order`);
    }

    if ((status === 'REJECTED' || status === 'CANCELLED') && !reason) {
      throw new BadRequestException(`reason is required when rejecting or cancelling an order`);
    }

    const estimated_ready_at = eta_mins ? new Date(Date.now() + eta_mins * 60000) : order.estimated_ready_at;

    const updatedOrder = await this.prisma.$transaction(async (tx) => {
      const updated = await tx.order.update({
        where: { id },
        data: {
          status,
          estimated_ready_at,
          ...(eta_mins ? { eta_minutes: eta_mins } : {}),
        },
      });

      await tx.orderStatusHistory.create({
        data: {
          order_id: id,
          to_status: status,
          metadata: reason ? { notes: reason } : undefined,
        },
      });

      if ((status === 'REJECTED' || status === 'CANCELLED') && order.payment_status === 'PAID') {
        const refund = await tx.refund.create({
          data: {
            order_id: id,
            requested_by: order.user_id,
            initiated_by: user.sub,
            amount: order.total_amount,
            status: 'PENDING',
            reason: reason || 'Order cancelled/rejected by vendor',
          },
        });
        await this.refundQueue.add('process-refund', { refund_id: refund.id });
      }

      return updated;
    });

    // Enqueue FCM notification
    await this.statusQueue.add('status-change', {
      order_id: id,
      status,
      user_id: order.user_id,
      reason,
      eta_mins,
    });

    // Emit WebSockets
    if (status === 'ACCEPTED') {
      this.ordersGateway.emitOrderAccepted(id, { order_id: id, status, eta_mins, estimated_ready_at });
      // Cancel pending auto-reject (canonical + legacy Bull id from older deploys)
      const pendingJob = await this.autoStatusQueue.getJob(autoRejectJobId(id));
      await pendingJob?.remove();
      const legacyJob = await this.autoStatusQueue.getJob(legacyAutoRejectJobId(id));
      await legacyJob?.remove();
    } else if (status === 'REJECTED') {
      this.ordersGateway.emitOrderRejected(id, { order_id: id, status, reject_reason: reason, refund_initiated: order.payment_status === 'PAID' });
    } else {
      this.ordersGateway.emitOrderStatusUpdate(id, { order_id: id, status });
    }
    // Notify the user's orders list so it refreshes without a manual pull-to-refresh.
    this.ordersGateway.emitMyOrdersRefresh(order.user_id);

    // Broadcast status change to all vendor devices (kitchen display, other tablets)
    this.vendorGateway.emitOrderStatusChanged(vendor.id, {
      order_id: id,
      order_number: order.order_number,
      status,
      ...(eta_mins ? { eta_mins, estimated_ready_at: estimated_ready_at ?? undefined } : {}),
    });

    // Invalidate Cache
    await this.redis.keys(`vendor_orders:v3:${vendor.id}:*`).then(keys => {
      if (keys.length) this.redis.del(...keys);
    });

    return { success: true, status, eta_mins, estimated_ready_at: updatedOrder.estimated_ready_at };
  }

  async editOrder(user: { sub: string }, id: string, dto: EditVendorOrderDto) {
    const vendor = await this.getVendorProfile(user.sub);
    const order = await this.prisma.order.findFirst({
      where: { id, vendor_id: vendor.id },
      include: {
        items: true
      }
    });

    if (!order) {
      throw new NotFoundException(`Order ${id} not found or doesn't belong to this vendor`);
    }

    if (order.status !== 'ACCEPTED' && order.status !== 'PREPARING') {
      throw new BadRequestException(`Order can only be edited in ACCEPTED or PREPARING status`);
    }

    const { update_items = [], remove_item_ids = [], reason } = dto;
    
    const allOrderItems = order.items.map(item => item.id);
    const validUpdates = update_items.every(item => allOrderItems.includes(item.order_item_id));
    const validRemoves = remove_item_ids.every(itemId => allOrderItems.includes(itemId));
    
    if (!validUpdates || !validRemoves) {
      throw new BadRequestException('Invalid item ids provided');
    }

    const oldItems = JSON.stringify(order.items);
    
    const updatedOrder = await this.prisma.$transaction(async (tx) => {
      if (remove_item_ids.length > 0) {
        await tx.orderItem.deleteMany({
          where: { id: { in: remove_item_ids } }
        });
      }

      for (const update of update_items) {
        const item = order.items.find(i => i.id === update.order_item_id);
        if (!item) continue;
        const newSubtotal = Number(item.unit_price) * update.quantity;

        await tx.orderItem.update({
          where: { id: update.order_item_id },
          data: { 
            quantity: update.quantity,
            subtotal: newSubtotal
          }
        });
      }

      const remainingItems = await tx.orderItem.findMany({
        where: { order_id: id },
      });

      if (remainingItems.length === 0) {
        throw new BadRequestException({
          code: 'CANNOT_REMOVE_ALL_ITEMS',
          message: 'An order must have at least one item.',
        });
      }

      const newTotal = remainingItems.reduce((sum, item) => sum + Number(item.subtotal), 0);
      const newItemCount = remainingItems.reduce((sum, item) => sum + item.quantity, 0);

      const updated = await tx.order.update({
        where: { id },
        data: {
          total_amount: newTotal + Number(order.tax_amount) - Number(order.discount_amount) - Number(order.subsidy_amount),
          subtotal: newTotal,
        },
        include: {
          items: true
        }
      });

      await tx.orderEditHistory.create({
        data: {
          order_id: id,
          old_items: JSON.parse(oldItems),
          new_items: updated.items as any,
          edited_by: user.sub,
          edited_by_role: 'VENDOR',
          reason
        }
      });

      return updated;
    });

    this.ordersGateway.emitOrderStatusUpdate(id, { order_id: id, event: 'order_edited', new_total: updatedOrder.total_amount });

    await this.prisma.notificationLog.create({
      data: {
        user_id: order.user_id,
        order_id: id,
        title: 'Order Updated by Vendor',
        body: `Your order #${order.order_number} was updated. New total: ₹${updatedOrder.total_amount}`,
        type: 'ORDER_EDIT',
        data: { deep_link: `/orders/${id}/track` },
      },
    });

    this.ordersGateway.emitMyOrdersRefresh(order.user_id);

    const prefs = await this.notificationsService.getPushPreferenceFlags(order.user_id);
    const tokens = await this.notificationsService.getConsumerFcmTokens(order.user_id);
    if (tokens.length > 0 && prefs.push_order_updates) {
      await this.fcmService.sendToTokens(tokens, {
        title: 'Order Updated by Vendor',
        body: `Your order #${order.order_number} was updated. New total: ₹${updatedOrder.total_amount}`,
        data: {
          order_id: id,
          type: 'ORDER_EDIT',
          deep_link: `/orders/${id}/track`,
        },
      });
    }

    await this.redis.keys(`vendor_orders:v3:${vendor.id}:*`).then(keys => {
      if (keys.length) this.redis.del(...keys);
    });

    return updatedOrder;
  }

  async updateEta(user: { sub: string }, id: string, dto: UpdateEtaDto) {
    const vendor = await this.getVendorProfile(user.sub);
    const order = await this.prisma.order.findFirst({
      where: { id, vendor_id: vendor.id },
    });

    if (!order) {
      throw new NotFoundException(`Order ${id} not found`);
    }

    const { eta_mins } = dto;
    const estimated_ready_at = new Date(Date.now() + eta_mins * 60000);

    const updated = await this.prisma.order.update({
      where: { id },
      data: { estimated_ready_at, eta_minutes: eta_mins },
      select: { id: true, order_number: true, user_id: true, estimated_ready_at: true, eta_minutes: true },
    });

    this.ordersGateway.emitOrderStatusUpdate(id, {
      order_id: id,
      event: 'eta_updated',
      eta_mins,
      estimated_ready_at,
    });

    await this.prisma.notificationLog.create({
      data: {
        user_id: updated.user_id,
        order_id: id,
        title: 'ETA Updated',
        body: `Your order #${updated.order_number} is now ready in ~${eta_mins} min.`,
        type: 'ETA_UPDATE',
        data: { deep_link: `/orders/${id}/track` },
      },
    });

    await this.statusQueue.add('status-change', {
      order_id: id,
      status: 'ETA_UPDATE',
      user_id: updated.user_id,
      eta_mins,
    });

    await this.redis.keys(`vendor_orders:v3:${vendor.id}:*`).then(keys => {
      if (keys.length) this.redis.del(...keys);
    });

    return updated;
  }

  async setRushFlag(user: { sub: string }, id: string) {
    const vendor = await this.getVendorProfile(user.sub);
    const order = await this.prisma.order.findFirst({
      where: { id, vendor_id: vendor.id },
      select: { id: true, order_number: true, user_id: true, is_priority: true, status: true },
    });
    if (!order) throw new NotFoundException(`Order ${id} not found`);

    if (order.is_priority) {
      return { order_id: id, is_priority: true, message: 'Already flagged as priority' };
    }

    await this.prisma.order.update({
      where: { id },
      data: { is_priority: true, priority_reason: 'Marked RUSH by kitchen staff' },
    });

    this.vendorGateway.emitRushFlagged(vendor.id, {
      order_id: id,
      order_number: order.order_number,
    });

    await this.prisma.notificationLog.create({
      data: {
        user_id: order.user_id,
        order_id: id,
        title: 'Your order is being rushed!',
        body: `Order #${order.order_number} has been flagged as priority by the kitchen.`,
        type: 'RUSH_FLAG',
        data: { deep_link: `/orders/${id}/track` },
      },
    });

    await this.redis.keys(`vendor_orders:v3:${vendor.id}:*`).then(keys => {
      if (keys.length) this.redis.del(...keys);
    });

    return { order_id: id, is_priority: true };
  }

  @Cron(CronExpression.EVERY_5_MINUTES)
  async autoPromotePreOrders() {
    const windowEnd = new Date(Date.now() + 30 * 60 * 1000); // now + 30 min

    const candidates = await this.prisma.order.findMany({
      where: {
        type: 'PRE_ORDER',
        is_priority: false,
        status: { in: ['PLACED', 'ACCEPTED', 'PREPARING'] },
        scheduled_for: { lte: windowEnd },
      },
      select: {
        id: true,
        order_number: true,
        user_id: true,
        vendor_id: true,
      },
    });

    if (candidates.length === 0) return;

    await this.prisma.order.updateMany({
      where: { id: { in: candidates.map(o => o.id) } },
      data: { is_priority: true, priority_reason: 'Auto-promoted: pre-order ETA within 30 min' },
    });

    // Group by vendor to emit one socket event per vendor room
    const byVendor = candidates.reduce<Record<string, typeof candidates>>((acc, o) => {
      (acc[o.vendor_id] ??= []).push(o);
      return acc;
    }, {});

    for (const [vendorId, orders] of Object.entries(byVendor)) {
      for (const order of orders) {
        this.vendorGateway.emitRushFlagged(vendorId, {
          order_id: order.id,
          order_number: order.order_number,
        });
      }
      await this.redis.keys(`vendor_orders:v3:${vendorId}:*`).then(keys => {
        if (keys.length) this.redis.del(...keys);
      });
    }

    // Notify users
    await this.prisma.notificationLog.createMany({
      data: candidates.map(o => ({
        user_id: o.user_id,
        order_id: o.id,
        title: 'Your pre-order is being prepared soon',
        body: `Order #${o.order_number} has been flagged as priority — kitchen is getting ready.`,
        type: 'RUSH_FLAG',
        data: { deep_link: `/orders/${o.id}/track` },
      })),
      skipDuplicates: true,
    });
  }

  async respondPriority(user: { sub: string }, id: string, dto: PriorityRespondDto) {
    const vendor = await this.getVendorProfile(user.sub);
    const order = await this.prisma.order.findFirst({
      where: { id, vendor_id: vendor.id },
    });

    if (!order) {
      throw new NotFoundException(`Order ${id} not found`);
    }

    const log = await this.prisma.orderPriorityLog.findFirst({
      where: { order_id: id, status: 'PENDING' },
      orderBy: { created_at: 'desc' }
    });

    if (!log) {
      throw new BadRequestException('No pending priority request found for this order');
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.orderPriorityLog.update({
        where: { id: log.id },
        data: {
          status: dto.action === 'APPROVE' ? 'APPROVED' : 'REJECTED',
          approved_by: user.sub
        }
      });

      if (dto.action === 'APPROVE') {
        await tx.order.update({
          where: { id },
          data: { is_priority: true }
        });
      }
    });

    this.ordersGateway.emitOrderStatusUpdate(id, { order_id: id, event: 'priority_responded', status: dto.action });

    await this.redis.keys(`vendor_orders:v3:${vendor.id}:*`).then(keys => {
      if (keys.length) this.redis.del(...keys);
    });

    return { success: true, action: dto.action };
  }

  async bulkAccept(user: { sub: string }, dto: BulkAcceptDto) {
    const vendor = await this.getVendorProfile(user.sub);
    const { order_ids, eta_mins } = dto;
    
    const orders = await this.prisma.order.findMany({
      where: { id: { in: order_ids }, vendor_id: vendor.id, status: 'PLACED' }
    });

    const validIds = orders.map(o => o.id);
    const failed_ids = order_ids.filter(id => !validIds.includes(id));
    const processed_ids: string[] = [];
    
    const estimated_ready_at = new Date(Date.now() + eta_mins * 60000);

    for (const order of orders) {
      try {
        await this.prisma.$transaction(async (tx) => {
          await tx.order.update({
            where: { id: order.id },
            data: { 
              status: 'ACCEPTED', 
              estimated_ready_at,
              ...(eta_mins ? { eta_minutes: eta_mins } : {}),
            }
          });
          await tx.orderStatusHistory.create({
            data: { order_id: order.id, to_status: 'ACCEPTED' }
          });
        });

        await this.statusQueue.add('status-change', {
          order_id: order.id,
          status: 'ACCEPTED',
          user_id: order.user_id,
          eta_mins,
        });

        this.ordersGateway.emitOrderAccepted(order.id, { order_id: order.id, status: 'ACCEPTED', eta_mins, estimated_ready_at });
        const pendingJob = await this.autoStatusQueue.getJob(autoRejectJobId(order.id));
        await pendingJob?.remove();
        const legacyJob = await this.autoStatusQueue.getJob(legacyAutoRejectJobId(order.id));
        await legacyJob?.remove();
        processed_ids.push(order.id);
      } catch (e) {
        failed_ids.push(order.id);
      }
    }

    await this.redis.keys(`vendor_orders:v3:${vendor.id}:*`).then(keys => {
      if (keys.length) this.redis.del(...keys);
    });

    return { success: true, processed_ids, failed_ids };
  }

  async getBatchSummary(user: { sub: string }) {
    const vendor = await this.getVendorProfile(user.sub);

    const activeOrders = await this.prisma.order.findMany({
      where: { vendor_id: vendor.id, status: { in: ['ACCEPTED', 'PREPARING'] } },
      include: { items: { include: { item: true } } }
    });

    const summary: Record<string, any> = {};

    for (const order of activeOrders) {
      for (const orderItem of order.items) {
        if (!summary[orderItem.item_id]) {
          summary[orderItem.item_id] = {
            item_id: orderItem.item_id,
            name: orderItem.name,
            total_quantity: 0,
            ACCEPTED: 0,
            PREPARING: 0
          };
        }
        
        summary[orderItem.item_id].total_quantity += orderItem.quantity;
        summary[orderItem.item_id][order.status] += orderItem.quantity;
      }
    }

    return { data: Object.values(summary) };
  }

  async batchStatus(user: { sub: string }, dto: BatchStatusDto) {
    const vendor = await this.getVendorProfile(user.sub);
    const { item_id, order_ids, status } = dto;

    const orders = await this.prisma.order.findMany({
      where: { 
        id: { in: order_ids }, 
        vendor_id: vendor.id,
        items: { some: { item_id } } 
      }
    });

    const validIds = orders.map(o => o.id);
    const failed_ids = order_ids.filter(id => !validIds.includes(id));
    const processed_ids: string[] = [];

    const validTransitions: Record<string, string[]> = {
      ACCEPTED: ['PREPARING'],
      PREPARING: ['READY'],
    };

    let count_updated = 0;
    const from_status = orders[0]?.status || 'ACCEPTED';

    for (const order of orders) {
      if (!validTransitions[order.status]?.includes(status as string)) {
        failed_ids.push(order.id);
        continue;
      }

      try {
        await this.prisma.$transaction(async (tx) => {
          await tx.order.update({
            where: { id: order.id },
            data: { status: status as OrderStatus }
          });
          
          await tx.orderStatusHistory.create({
            data: { order_id: order.id, to_status: status as OrderStatus }
          });
        });

        await this.statusQueue.add('status-change', {
          order_id: order.id,
          status,
          user_id: order.user_id,
        });

        this.ordersGateway.emitOrderStatusUpdate(order.id, { order_id: order.id, status });
        processed_ids.push(order.id);
        count_updated++;
      } catch (e) {
        failed_ids.push(order.id);
      }
    }

    if (count_updated > 0) {
      await this.prisma.batchLog.create({
        data: {
          vendor_id: vendor.id,
          item_id,
          count_updated,
          from_status: from_status as OrderStatus,
          to_status: status as OrderStatus,
          updated_by: user.sub
        }
      });
    }

    await this.redis.keys(`vendor_orders:v3:${vendor.id}:*`).then(keys => {
      if (keys.length) this.redis.del(...keys);
    });

    return { success: true, processed_ids, failed_ids };
  }

  async getStats(user: { sub: string }, date?: string) {
    const vendor = await this.getVendorProfile(user.sub);
    
    let targetDate = new Date();
    if (date) {
      targetDate = new Date(date);
    }
    
    const startOfDay = new Date(targetDate.setHours(0,0,0,0));
    const endOfDay = new Date(targetDate.setHours(23,59,59,999));

    const cacheKey = `vendor_stats:${vendor.id}:${startOfDay.toISOString()}`;
    const cached = await this.redis.get(cacheKey);
    if (cached) {
      return JSON.parse(cached);
    }

    const [orders, revenueAgg] = await Promise.all([
      this.prisma.order.findMany({
        where: {
          vendor_id: vendor.id,
          placed_at: { gte: startOfDay, lte: endOfDay }
        },
        select: { status: true, total_amount: true, is_priority: true }
      }),
      this.prisma.order.aggregate({
        where: {
          vendor_id: vendor.id,
          status: 'COMPLETED',
          placed_at: { gte: startOfDay, lte: endOfDay }
        },
        _sum: { total_amount: true }
      })
    ]);

    const stats = {
      total_orders: orders.length,
      completed_orders: orders.filter(o => o.status === 'COMPLETED').length,
      cancelled_orders: orders.filter(o => o.status === 'CANCELLED' || o.status === 'REJECTED').length,
      priority_orders: orders.filter(o => o.is_priority).length,
      revenue: revenueAgg._sum.total_amount || 0
    };

    await this.redis.set(cacheKey, JSON.stringify(stats), 60);
    return stats;
  }

  async getCapacityCheck(user: { sub: string }) {
    const vendor = await this.prisma.vendorProfile.findUnique({
      where: { user_id: user.sub },
      include: { settings: true },
    });
    if (!vendor) {
      throw new NotFoundException({ code: 'VENDOR_NOT_FOUND', message: 'Vendor profile not found.' });
    }

    const activeOrders = await this.prisma.order.count({
      where: { vendor_id: vendor.id, status: { in: ['ACCEPTED', 'PREPARING'] } },
    });

    const orderLimits = vendor.settings?.order_limits as {
      daily_max?: number;
      concurrent_max?: number;
      max_parallel_preparing?: number;
      max_orders_per_hour?: number;
      max_per_hour?: number;
    } | null;
    const concurrentMax =
      orderLimits?.concurrent_max ?? orderLimits?.max_parallel_preparing ?? orderLimits?.max_orders_per_hour ?? orderLimits?.max_per_hour ?? 20;

    return {
      current_active_orders: activeOrders,
      concurrent_max: concurrentMax,
      utilization_pct: Math.round((activeOrders / concurrentMax) * 100),
      accepts_orders: vendor.accepts_orders,
    };
  }
}
