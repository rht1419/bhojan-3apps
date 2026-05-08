import {
  Injectable,
  BadRequestException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import {
  OrderStatus,
  PaymentStatus,
  RefundStatus,
  Role,
} from '@prisma/client';
import { InjectQueue } from '@nestjs/bull';
import type { Queue } from 'bull';
import { AdminUpdateOrderStatusDto } from './dto/admin-update-order-status.dto.js';
import { AdminAssignVendorDto } from './dto/admin-assign-vendor.dto.js';
import { AdminIssueRefundDto } from './dto/admin-issue-refund.dto.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';

@Injectable()
export class AdminOrdersService {
  constructor(
    private readonly prisma: PrismaService,
    @InjectQueue('refund-processing') private readonly refundQueue: Queue,
  ) {}

  async listOrders(query: any) {
    const page = Math.max(1, Number(query?.page ?? 1));
    const limit = Math.min(200, Math.max(1, Number(query?.limit ?? 50)));
    const skip = (page - 1) * limit;

    const from = query?.from ? new Date(query.from) : undefined;
    const to = query?.to ? new Date(query.to) : undefined;

    const where: any = {
      ...(query?.tenant_id && { tenant_id: query.tenant_id }),
      ...(query?.vendor_id && { vendor_id: query.vendor_id }),
      ...(query?.status && { status: query.status }),
      ...(query?.type && { type: query.type }),
      ...(query?.payment_status && { payment_status: query.payment_status }),
      ...((from || to) && {
        placed_at: {
          ...(from && { gte: from }),
          ...(to && { lte: to }),
        },
      }),
    };

    if (query?.q) {
      const q = String(query.q).trim();
      if (q.length > 0) {
        where.OR = [
          { order_number: { contains: q, mode: 'insensitive' } },
          { user: { full_name: { contains: q, mode: 'insensitive' } } },
        ];
      }
    }

    const [rowsRaw, total, totalRevenue, totalOrders, completedCount, pendingRefunds] =
      await this.prisma.$transaction([
        this.prisma.order.findMany({
          where,
          skip,
          take: limit,
          orderBy: { placed_at: 'desc' },
          include: {
            tenant: { select: { name: true } },
            vendor: { select: { business_name: true } },
            user: { select: { full_name: true } },
            refunds: {
              select: { id: true },
            },
          },
        }),
        this.prisma.order.count({ where }),
        this.prisma.order.aggregate({
          where: { ...where, status: OrderStatus.COMPLETED },
          _sum: { total_amount: true },
        }),
        this.prisma.order.count({ where }),
        this.prisma.order.count({
          where: { ...where, status: OrderStatus.COMPLETED },
        }),
        this.prisma.refund.count({
          where: {
            status: { in: [RefundStatus.PENDING, RefundStatus.APPROVED] },
          },
        }),
      ]);

    const rows = rowsRaw.map((row) => ({
      order_id: row.id,
      order_number: row.order_number,
      tenant_name: row.tenant?.name,
      vendor_name: row.vendor?.business_name,
      user_name: row.user?.full_name ?? 'Unknown',
      status: row.status,
      payment_status: row.payment_status,
      total_amount: Number(row.total_amount),
      placed_at: row.placed_at,
      has_refund: row.refunds.length > 0,
    }));

    const completionRatePct =
      totalOrders > 0 ? Number(((completedCount / totalOrders) * 100).toFixed(1)) : 0;

    return {
      rows,
      kpis: {
        total_orders: totalOrders,
        total_revenue: Number(totalRevenue._sum.total_amount ?? 0),
        pending_refunds: pendingRefunds,
        completion_rate_pct: completionRatePct,
      },
      pagination: { total, page, limit },
    };
  }

  async getOrder(id: string) {
    const order = await this.prisma.order.findUnique({
      where: { id },
      include: {
        items: true,
        status_history: { orderBy: { changed_at: 'desc' } },
        edit_history: { orderBy: { edited_at: 'desc' } },
        refunds: { orderBy: { created_at: 'desc' } },
        admin_audit_logs: { orderBy: { created_at: 'desc' }, include: { admin: true } },
        user: { select: { full_name: true, email: true } },
        vendor: { select: { business_name: true, logo_url: true } },
      },
    });
    if (!order) {
      throw new NotFoundException({
        code: 'ORDER_NOT_FOUND',
        message: 'Order not found',
      });
    }

    return {
      order: {
        ...order,
        total_amount: Number(order.total_amount),
        subtotal: Number(order.subtotal),
        tax_amount: Number(order.tax_amount),
        discount_amount: Number(order.discount_amount),
        subsidy_amount: Number(order.subsidy_amount),
        wallet_amount_used: Number(order.wallet_amount_used),
      },
      items: order.items.map(i => ({
        ...i,
        unit_price: Number(i.unit_price),
        subtotal: Number(i.subtotal),
      })),
      timeline: order.status_history,
      edit_history: order.edit_history,
      refunds: order.refunds,
      admin_notes: order.admin_note
        ? [
            {
              note: order.admin_note,
              added_at: order.updated_at,
            },
          ]
        : [],
      audit: order.admin_audit_logs.map((log) => ({
        action: log.action,
        reason: log.reason,
        metadata: log.metadata,
        created_at: log.created_at,
        admin_name: log.admin.full_name,
      })),
    };
  }

  async updateStatus(id: string, dto: AdminUpdateOrderStatusDto, actor: JwtPayload) {
    if (actor.role !== Role.SUPER_ADMIN) {
      throw new ForbiddenException({
        code: 'ADMIN_OVERRIDE_FORBIDDEN',
        message: 'Only SUPER_ADMIN can force order status',
      });
    }

    const order = await this.prisma.order.findUnique({ where: { id } });
    if (!order) {
      throw new NotFoundException({
        code: 'ORDER_NOT_FOUND',
        message: 'Order not found',
      });
    }

    const reason = dto.reason?.trim() || 'Force status update by admin';
    const now = new Date();

    const updated = await this.prisma.$transaction(async (tx) => {
      const updatedOrder = await tx.order.update({
        where: { id },
        data: {
          status: dto.status,
          cancel_reason: dto.status === OrderStatus.CANCELLED ? reason : order.cancel_reason,
          cancelled_at: dto.status === OrderStatus.CANCELLED ? now : order.cancelled_at,
          cancelled_by: dto.status === OrderStatus.CANCELLED ? actor.sub : order.cancelled_by,
          cancelled_by_role:
            dto.status === OrderStatus.CANCELLED ? 'ADMIN' : order.cancelled_by_role,
          last_modified_by_admin: actor.sub,
        },
      });

      await tx.orderStatusHistory.create({
        data: {
          order_id: id,
          from_status: order.status,
          to_status: dto.status,
          changed_by: actor.sub,
          changed_by_role: 'ADMIN',
          metadata: { reason },
        },
      });

      await tx.adminAuditLog.create({
        data: {
          order_id: id,
          admin_id: actor.sub,
          action: 'FORCE_STATUS',
          reason,
          metadata: { old_status: order.status, new_status: dto.status },
        },
      });

      if (dto.status === OrderStatus.CANCELLED && order.payment_status === PaymentStatus.PAID) {
        const existingRefund = await tx.refund.findFirst({
          where: {
            order_id: id,
            status: { in: [RefundStatus.PENDING, RefundStatus.APPROVED, RefundStatus.PROCESSED] },
          },
        });
        if (!existingRefund) {
          const refund = await tx.refund.create({
            data: {
              order_id: id,
              amount: order.total_amount,
              reason,
              status: RefundStatus.PENDING,
              initiated_by: actor.sub,
              requested_by: actor.sub,
            },
          });
          await this.refundQueue.add('process-refund', { refund_id: refund.id });
        }
      }

      return updatedOrder;
    });

    return { success: true, status: updated.status };
  }

  async assignVendor(id: string, dto: AdminAssignVendorDto, actor: JwtPayload) {
    const order = await this.prisma.order.findUnique({ where: { id } });
    if (!order) {
      throw new NotFoundException({
        code: 'ORDER_NOT_FOUND',
        message: 'Order not found',
      });
    }

    const vendor = await this.prisma.vendorProfile.findUnique({
      where: { id: dto.vendor_id },
      select: { id: true },
    });
    if (!vendor) {
      throw new NotFoundException({
        code: 'VENDOR_NOT_FOUND',
        message: 'Target vendor not found',
      });
    }
    const mapping = await this.prisma.tenantVendorMapping.findFirst({
      where: {
        tenant_id: order.tenant_id,
        vendor_id: dto.vendor_id,
        is_visible: true,
      },
      select: { id: true },
    });
    if (!mapping) {
      throw new BadRequestException({
        code: 'TENANT_MISMATCH',
        message: 'Vendor is not active for the order tenant',
      });
    }

    const updated = await this.prisma.$transaction(async (tx) => {
      const updatedOrder = await tx.order.update({
        where: { id },
        data: {
          vendor_id: dto.vendor_id,
          last_modified_by_admin: actor.sub,
        },
      });

      await tx.adminAuditLog.create({
        data: {
          order_id: id,
          admin_id: actor.sub,
          action: 'ASSIGN_VENDOR',
          metadata: { old_vendor_id: order.vendor_id, new_vendor_id: dto.vendor_id },
        },
      });
      return updatedOrder;
    });

    return { success: true, order_id: updated.id, vendor_id: updated.vendor_id };
  }

  async issueRefund(id: string, dto: AdminIssueRefundDto, actor: JwtPayload) {
    const order = await this.prisma.order.findUnique({ where: { id } });
    if (!order) {
      throw new NotFoundException({
        code: 'ORDER_NOT_FOUND',
        message: 'Order not found',
      });
    }

    if (order.payment_status !== PaymentStatus.PAID) {
      throw new BadRequestException({
        code: 'ORDER_NOT_PAID',
        message: 'Refund can only be initiated for paid orders',
      });
    }

    const amount = Number(dto.amount);
    const total = Number(order.total_amount);
    if (amount > total) {
      throw new BadRequestException({
        code: 'AMOUNT_EXCEEDS_TOTAL',
        message: 'Refund amount cannot exceed order total',
      });
    }

    const existingRefund = await this.prisma.refund.findFirst({
      where: {
        order_id: id,
        status: { in: [RefundStatus.APPROVED, RefundStatus.PROCESSED] },
      },
    });
    if (existingRefund) {
      throw new BadRequestException({
        code: 'REFUND_ALREADY_EXISTS',
        message: 'Approved/processed refund already exists for this order',
      });
    }

    const reason = dto.reason?.trim() || 'Manual admin refund';
    const refund = await this.prisma.$transaction(async (tx) => {
      const created = await tx.refund.create({
        data: {
          order_id: id,
          amount,
          reason,
          status: RefundStatus.APPROVED,
          initiated_by: actor.sub,
          requested_by: actor.sub,
        },
      });
      await tx.adminAuditLog.create({
        data: {
          order_id: id,
          admin_id: actor.sub,
          action: 'MANUAL_REFUND',
          reason,
          metadata: { amount },
        },
      });
      return created;
    });

    await this.refundQueue.add('process-refund', { refund_id: refund.id });
    return { success: true, refund_id: refund.id, status: refund.status };
  }

  async addAdminNote(id: string, note: string, adminId: string) {
    const order = await this.prisma.order.findUnique({ where: { id } });
    if (!order) throw new NotFoundException('Order not found');

    await this.prisma.order.update({
      where: { id },
      data: {
        admin_note: note,
      },
    });

    return {
      note,
      added_by: adminId,
      added_at: new Date(),
    };
  }

  async getAnalytics(from?: string, to?: string) {
    const fromDate = from ? new Date(from) : undefined;
    const toDate = to ? new Date(to) : undefined;

    const where: any = {
      ...((fromDate || toDate) && {
        placed_at: {
          ...(fromDate && { gte: fromDate }),
          ...(toDate && { lte: toDate }),
        },
      }),
    };

    const [
      total,
      completed,
      cancelled,
      rejected,
      revenue,
      refundsTotal,
      avgOrder,
    ] = await this.prisma.$transaction([
      this.prisma.order.count({ where }),
      this.prisma.order.count({ where: { ...where, status: OrderStatus.COMPLETED } }),
      this.prisma.order.count({ where: { ...where, status: OrderStatus.CANCELLED } }),
      this.prisma.order.count({ where: { ...where, status: OrderStatus.REJECTED } }),
      this.prisma.order.aggregate({
        where: { ...where, status: OrderStatus.COMPLETED },
        _sum: { total_amount: true },
      }),
      this.prisma.refund.aggregate({
        where: {
          ...(fromDate || toDate
            ? {
                created_at: {
                  ...(fromDate && { gte: fromDate }),
                  ...(toDate && { lte: toDate }),
                },
              }
            : {}),
          status: { in: [RefundStatus.APPROVED, RefundStatus.PROCESSED] },
        },
        _sum: { amount: true },
      }),
      this.prisma.order.aggregate({
        where: { ...where, status: OrderStatus.COMPLETED },
        _avg: { total_amount: true },
      }),
    ]);

    const completionRate = total > 0 ? Number(((completed / total) * 100).toFixed(1)) : 0;

    return {
      period: { from: from ?? null, to: to ?? null },
      orders: {
        total,
        completed,
        cancelled,
        rejected,
        completion_rate_pct: completionRate,
        total_revenue: Number(revenue._sum.total_amount ?? 0),
        refunds_total: Number(refundsTotal._sum.amount ?? 0),
        avg_order_value: Number(avgOrder._avg.total_amount ?? 0),
      },
    };
  }
}
