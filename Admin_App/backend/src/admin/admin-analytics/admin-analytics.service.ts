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

  async getNotificationAnalytics(tenantId?: string, from?: string, to?: string) {
    const where: any = {};
    if (tenantId) where.tenant_id = tenantId;
    if (from || to) {
      where.sent_at = {
        ...(from ? { gte: new Date(from) } : {}),
        ...(to ? { lte: new Date(to) } : {}),
      };
    } else {
      // Default to last 30 days
      const thirtyDaysAgo = new Date();
      thirtyDaysAgo.setDate(thirtyDaysAgo.getDate() - 30);
      where.sent_at = { gte: thirtyDaysAgo };
    }

    const broadcasts = await this.prisma.notificationBroadcast.findMany({
      where,
      include: {
        delivery_logs: {
          select: { delivered: true, opened: true },
        },
        tenant: { select: { name: true } },
      },
      orderBy: { sent_at: 'desc' },
    });

    const kpis = {
      totalSent: 0,
      totalDelivered: 0,
      totalOpened: 0,
    };

    const trendMap = new Map<string, { date: string; volume: number; opens: number }>();
    const templatesMap = new Map<string, { name: string; type: string; sent: number; opened: number }>();

    for (const b of broadcasts) {
      const sentCount = b.total_sent || b.delivery_logs.length;
      const openedCount = b.delivery_logs.filter(l => l.opened).length;
      const deliveredCount = b.delivery_logs.filter(l => l.delivered).length;

      kpis.totalSent += sentCount;
      kpis.totalOpened += openedCount;
      kpis.totalDelivered += deliveredCount;

      // Trend data (Daily)
      if (b.sent_at) {
        const dateStr = b.sent_at.toISOString().split('T')[0];
        const trend = trendMap.get(dateStr) ?? { date: dateStr, volume: 0, opens: 0 };
        trend.volume += sentCount;
        trend.opens += openedCount;
        trendMap.set(dateStr, trend);
      }

      // Template performance
      const templateName = b.title; // Using title as template name for now
      const template = templatesMap.get(templateName) ?? { name: templateName, type: b.segment_type, sent: 0, opened: 0 };
      template.sent += sentCount;
      template.opened += openedCount;
      templatesMap.set(templateName, template);
    }

    const trend = Array.from(trendMap.values())
      .sort((a, b) => a.date.localeCompare(b.date))
      .map(t => ({
        date: new Date(t.date),
        volume: t.volume,
        openRate: t.volume > 0 ? parseFloat(((t.opens / t.volume) * 100).toFixed(1)) : 0,
        clickRate: t.volume > 0 ? parseFloat(((t.opens / t.volume) * 100).toFixed(1)) : 0,
      }));

    const templates = Array.from(templatesMap.values()).map(t => ({
      name: t.name,
      type: t.type,
      sent: t.sent,
      openRate: t.sent > 0 ? parseFloat(((t.opened / t.sent) * 100).toFixed(1)) : 0,
      ctr: t.sent > 0 ? parseFloat(((t.opened / t.sent) * 100).toFixed(1)) : 0,
    }));

    // Multi-channel breakdown
    const byChannel: Record<string, any> = {};
    const deliveryLogs = broadcasts.flatMap(b => b.delivery_logs);
    const channelNames = ['PUSH', 'EMAIL', 'SMS'];
    
    for (const ch of channelNames) {
      const chLogs = deliveryLogs.filter(l => (l as any).channel === ch);
      if (chLogs.length > 0) {
        byChannel[ch] = {
          sent: chLogs.length,
          delivered: chLogs.filter(l => l.delivered).length,
          opened: chLogs.filter(l => l.opened).length,
        };
      }
    }

    return {
      kpis: {
        totalSent: kpis.totalSent,
        deliveryRate: kpis.totalSent > 0 ? parseFloat(((kpis.totalDelivered / kpis.totalSent) * 100).toFixed(1)) : 0,
        openRate: kpis.totalSent > 0 ? parseFloat(((kpis.totalOpened / kpis.totalSent) * 100).toFixed(1)) : 0,
        ctr: kpis.totalSent > 0 ? parseFloat(((kpis.totalOpened / kpis.totalSent) * 100).toFixed(1)) : 0,
      },
      trend,
      templates,
      byChannel,
      availableTenants: ['ALL', ...(await this.prisma.tenant.findMany({ select: { id: true } })).map(t => t.id)],
    };
  }

  async exportNotificationAnalyticsCsv(tenantId?: string, from?: string, to?: string) {
    const where: any = {};
    if (tenantId) where.tenant_id = tenantId;
    if (from || to) {
      where.sent_at = {
        ...(from ? { gte: new Date(from) } : {}),
        ...(to ? { lte: new Date(to) } : {}),
      };
    }

    const logs = await this.prisma.notificationDeliveryLog.findMany({
      where: {
        broadcast: where,
      },
      include: {
        broadcast: {
          select: { title: true, segment_type: true, sent_at: true },
        },
        user: {
          select: { full_name: true, email: true, employee_id: true },
        },
      },
      orderBy: { sent_at: 'desc' },
    });

    const lines: string[] = [];
    lines.push('Notification Analytics Export');
    lines.push(`Exported At,${new Date().toISOString()}`);
    lines.push(`Tenant,${tenantId ?? 'All'}`);
    lines.push(`Period,${from ?? 'Start'} to ${to ?? 'Now'}`);
    lines.push('');
    lines.push('Broadcast ID,Title,Segment,User Name,User Email,Employee ID,Status,Sent At,Opened At');

    for (const log of logs) {
      const status = log.opened ? 'Opened' : (log.delivered ? 'Delivered' : 'Failed');
      lines.push(
        `${log.broadcast_id},"${log.broadcast.title}",${log.broadcast.segment_type},"${log.user.full_name}",${log.user.email},${log.user.employee_id ?? ''},${status},${log.sent_at.toISOString()},${log.opened_at?.toISOString() ?? ''}`
      );
    }

    return lines.join('\n');
  }
}
