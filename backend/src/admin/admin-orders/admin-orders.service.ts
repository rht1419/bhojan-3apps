import { Injectable, NotFoundException, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';

@Injectable()
export class AdminOrdersService {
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
    page?: string;
    limit?: string;
  }) {
    const pageNum = Number(query.page || 1);
    const limitNum = Number(query.limit || 50);
    const skip = (pageNum - 1) * limitNum;

    const where: any = {};

    if (query.tenant_id) where.tenant_id = query.tenant_id;
    if (query.vendor_id) where.vendor_id = query.vendor_id;
    if (query.status) where.status = query.status;
    if (query.type) where.type = query.type;
    if (query.payment_status) where.payment_status = query.payment_status;

    if (query.from || query.to) {
      where.placed_at = {};
      if (query.from) where.placed_at.gte = new Date(query.from);
      if (query.to) where.placed_at.lte = new Date(query.to);
    }

    if (query.q) {
      where.OR = [
        { order_number: { contains: query.q, mode: 'insensitive' } },
        { user: { full_name: { contains: query.q, mode: 'insensitive' } } },
      ];
    }

    const [rows, total] = await Promise.all([
      this.prisma.order.findMany({
        where,
        skip,
        take: limitNum,
        orderBy: { placed_at: 'desc' },
        include: {
          tenant: { select: { name: true } },
          vendor: { select: { business_name: true } },
          user: { select: { full_name: true } },
        },
      }),
      this.prisma.order.count({ where }),
    ]);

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
        has_refund: false,
      })),
      kpis,
      pagination: { total, page: pageNum, limit: limitNum },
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

  async getOrder(id: string) {
    const order = await this.prisma.order.findUnique({
      where: { id },
      include: {
        items: true,
        status_history: { orderBy: { changed_at: 'asc' } },
        vendor: { select: { id: true, business_name: true, logo_url: true } },
        user: { select: { id: true, full_name: true, email: true } },
        refunds: true,
        edit_history: true,
      },
    });

    if (!order) throw new NotFoundException('Order not found');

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
      audit: [], 
    };
  }

  async updateStatus(id: string, dto: { status: string; reason: string }, adminId: string) {
    const order = await this.prisma.order.findUnique({ where: { id } });
    if (!order) throw new NotFoundException('Order not found');

    const updated = await this.prisma.order.update({
      where: { id },
      data: {
        status: dto.status as any,
        status_history: {
          create: {
            from_status: order.status,
            to_status: dto.status as any,
            changed_by: adminId,
            changed_by_role: 'ADMIN',
            metadata: dto.reason ? { reason: dto.reason } : undefined,
          },
        },
      },
    });

    return { success: true, status: updated.status };
  }

  async issueRefund(id: string, dto: { amount: number; reason: string }, adminId: string) {
    const order = await this.prisma.order.findUnique({ where: { id } });
    if (!order) throw new NotFoundException('Order not found');

    if (Number(order.total_amount) < dto.amount) {
      throw new BadRequestException('Refund amount exceeds order total');
    }

    const refund = await this.prisma.refund.create({
      data: {
        order_id: id,
        amount: dto.amount,
        reason: dto.reason,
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
    const where: any = {};
    if (from || to) {
      where.placed_at = {};
      if (from) where.placed_at.gte = new Date(from);
      if (to) where.placed_at.lte = new Date(to);
    }

    const [totalOrders, completedOrders, cancelledOrders, revenue] = await Promise.all([
      this.prisma.order.count({ where }),
      this.prisma.order.count({ where: { ...where, status: 'COMPLETED' } }),
      this.prisma.order.count({ where: { ...where, status: 'CANCELLED' } }),
      this.prisma.order.aggregate({
        where: { ...where, status: 'COMPLETED' },
        _sum: { total_amount: true },
      }),
    ]);

    return {
      total_orders: totalOrders,
      completed_orders: completedOrders,
      cancelled_orders: cancelledOrders,
      total_revenue: Number(revenue._sum.total_amount || 0),
      avg_order_value: totalOrders > 0 ? Number((Number(revenue._sum.total_amount || 0) / totalOrders).toFixed(2)) : 0,
    };
  }

  async assignVendor(id: string, dto: { vendor_id: string }) {
    const order = await this.prisma.order.findUnique({ where: { id } });
    if (!order) throw new NotFoundException('Order not found');

    const updated = await this.prisma.order.update({
      where: { id },
      data: { vendor_id: dto.vendor_id },
    });

    return { success: true, vendor_id: updated.vendor_id };
  }
}
