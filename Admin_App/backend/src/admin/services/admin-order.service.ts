import { Injectable, NotFoundException, ForbiddenException, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import { Role } from '@prisma/client';

@Injectable()
export class AdminOrderService {
  constructor(private readonly prisma: PrismaService) {}

  async listOrders(query: {
    tenant_id?: string;
    vendor_id?: string;
    status?: string;
    type?: string;
    payment_status?: string;
    from?: string;
    to?: string;
    q?: string;
    page?: number;
    limit?: number;
  }) {
    const {
      tenant_id,
      vendor_id,
      status,
      type,
      payment_status,
      from,
      to,
      q,
      page = 1,
      limit = 50,
    } = query;

    const skip = (page - 1) * limit;

    const where: any = {};

    if (tenant_id) where.tenant_id = tenant_id;
    if (vendor_id) where.vendor_id = vendor_id;
    if (status) where.status = status;
    if (type) where.type = type;
    if (payment_status) where.payment_status = payment_status;

    if (from || to) {
      where.placed_at = {};
      if (from) where.placed_at.gte = new Date(from);
      if (to) where.placed_at.lte = new Date(to);
    }

    if (q) {
      where.OR = [
        { order_number: { contains: q, mode: 'insensitive' } },
        { user: { full_name: { contains: q, mode: 'insensitive' } } },
      ];
    }

    const [rows, total] = await Promise.all([
      this.prisma.order.findMany({
        where,
        skip,
        take: limit,
        orderBy: { placed_at: 'desc' },
        include: {
          tenant: { select: { name: true } },
          vendor: { select: { business_name: true } },
          user: { select: { full_name: true } },
        },
      }),
      this.prisma.order.count({ where }),
    ]);

    // Compute KPIs
    const kpis = await this.computeKPIs(where);

    return {
      rows: rows.map((r) => ({
        order_id: r.id,
        order_number: r.order_number,
        tenant_name: r.tenant?.name,
        vendor_name: r.vendor?.business_name,
        user_name: r.user?.full_name,
        status: r.status,
        payment_status: r.payment_status,
        total_amount: Number(r.total_amount),
        placed_at: r.placed_at,
        has_refund: false, // Will implement refund check later
      })),
      kpis,
      pagination: { total, page, limit },
    };
  }

  private async computeKPIs(where: any) {
    const [totalOrders, totalRevenue, pendingRefunds] = await Promise.all([
      this.prisma.order.count({ where }),
      this.prisma.order.aggregate({
        where: { ...where, status: 'COMPLETED' },
        _sum: { total_amount: true },
      }),
      this.prisma.refund.count({
        where: { status: 'PENDING' },
      }),
    ]);

    const completed = await this.prisma.order.count({
      where: { ...where, status: 'COMPLETED' },
    });

    const completionRate = totalOrders > 0 ? (completed / totalOrders) * 100 : 0;

    return {
      total_orders: totalOrders,
      total_revenue: Number(totalRevenue._sum.total_amount || 0),
      pending_refunds: pendingRefunds,
      completion_rate_pct: Number(completionRate.toFixed(1)),
    };
  }

  async getOrderDetail(id: string) {
    const order = await this.prisma.order.findUnique({
      where: { id },
      include: {
        items: true,
        status_history: true,
        vendor: { select: { id: true, business_name: true, logo_url: true } },
        user: { select: { id: true, full_name: true, email: true } },
        refunds: true,
        edit_history: true,
      },
    });

    if (!order) throw new NotFoundException('Order not found');

    // Parse internal notes from metadata or separate table if exists
    // For now, let's assume notes is a JSON field on Order
    const adminNotes = order.admin_note ? [{ note: order.admin_note, added_by: 'Admin', added_at: order.updated_at }] : [];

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
      admin_notes: adminNotes,
      audit: [], // Will implement audit logs later
    };
  }

  async forceUpdateStatus(id: string, status: string, reason: string, adminId: string) {
    const order = await this.prisma.order.findUnique({ where: { id } });
    if (!order) throw new NotFoundException('Order not found');

    const updated = await this.prisma.order.update({
      where: { id },
      data: {
        status: status as any,
        status_history: {
          create: {
            from_status: order.status,
            to_status: status as any,
            changed_by: adminId,
            changed_by_role: 'ADMIN',
            metadata: reason ? { reason } : undefined,
          },
        },
      },
    });

    return { success: true, status: updated.status };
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

  async forceRefund(id: string, amount: number, reason: string, adminId: string) {
    const order = await this.prisma.order.findUnique({ where: { id } });
    if (!order) throw new NotFoundException('Order not found');

    if (Number(order.total_amount) < amount) {
      throw new BadRequestException('Refund amount exceeds order total');
    }

    const refund = await this.prisma.refund.create({
      data: {
        order_id: id,
        amount,
        reason,
        status: 'APPROVED',
        initiated_by: adminId,
        requested_by: adminId,
      },
    });

    return {
      success: true,
      refund_id: refund.id,
      status: refund.status,
    };
  }
}
