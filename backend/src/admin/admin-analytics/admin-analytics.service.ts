import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';

@Injectable()
export class AdminAnalyticsService {
  constructor(private readonly prisma: PrismaService) {}

  async getRecurringSummary(from?: string, to?: string) {
    const where: { created_at?: { gte?: Date; lte?: Date } } = {};
    if (from || to) {
      where.created_at = {
        ...(from ? { gte: new Date(from) } : {}),
        ...(to ? { lte: new Date(to) } : {}),
      };
    }

    const rows = await this.prisma.recurringOrder.findMany({
      where,
      include: {
        generated_orders: { select: { id: true } },
        pauses: { where: { resumed_at: null } },
      },
    });

    const byTenantMap = new Map<
      string,
      {
        tenant_id: string;
        active_count: number;
        paused_count: number;
        cancelled_count: number;
        total_generated_orders: number;
      }
    >();

    for (const row of rows) {
      const tenant = byTenantMap.get(row.tenant_id) ?? {
        tenant_id: row.tenant_id,
        active_count: 0,
        paused_count: 0,
        cancelled_count: 0,
        total_generated_orders: 0,
      };

      if (!row.is_active) {
        tenant.cancelled_count += 1;
      } else if (row.pauses.length > 0) {
        tenant.paused_count += 1;
      } else {
        tenant.active_count += 1;
      }

      tenant.total_generated_orders += row.generated_orders.length;
      byTenantMap.set(row.tenant_id, tenant);
    }

    const by_tenant = Array.from(byTenantMap.values());
    const summary = by_tenant.reduce(
      (acc, t) => ({
        total_active: acc.total_active + t.active_count,
        total_paused: acc.total_paused + t.paused_count,
        total_cancelled: acc.total_cancelled + t.cancelled_count,
        total_orders_generated: acc.total_orders_generated + t.total_generated_orders,
      }),
      {
        total_active: 0,
        total_paused: 0,
        total_cancelled: 0,
        total_orders_generated: 0,
      },
    );

    return {
      by_tenant,
      summary,
      period: { from: from ?? null, to: to ?? null },
    };
  }
}
