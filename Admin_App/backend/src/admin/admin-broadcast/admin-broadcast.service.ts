import { Injectable, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import type { Queue } from 'bull';
import { InjectQueue } from '@nestjs/bull';
import { CreateBroadcastDto } from './dto/create-broadcast.dto.js';
import { BroadcastSegmentType } from '@prisma/client';

@Injectable()
export class AdminBroadcastService {
  constructor(
    private readonly prisma: PrismaService,
    @InjectQueue('notification-fanout') private readonly fanoutQueue: Queue,
  ) {}

  async sendBroadcast(dto: CreateBroadcastDto, adminId: string) {
    // Determine the target for the queue
    let target = 'ALL';
    if (dto.segment.type === 'ALL') target = 'ALL';
    else if (dto.segment.type === 'ALL_VENDORS') target = 'ALL_VENDORS';
    else if (dto.segment.type === 'SPECIFIC_TENANT') {
      if (!dto.segment.tenant_id) throw new BadRequestException('tenant_id is required for SPECIFIC_TENANT');
      target = `TENANT:${dto.segment.tenant_id}`;
    }
    else if (dto.segment.type === 'SPECIFIC_VENDOR') {
      if (!dto.segment.vendor_id) throw new BadRequestException('vendor_id is required for SPECIFIC_VENDOR');
      target = `VENDOR:${dto.segment.vendor_id}`;
    }

    const broadcast = await this.prisma.notificationBroadcast.create({
      data: {
        title: dto.title,
        body: dto.body,
        data: dto.data || {},
        segment_type: dto.segment.type,
        segment_id: dto.segment.tenant_id || dto.segment.vendor_id || null,
        deep_link: dto.deep_link || null,
        scheduled_at: dto.schedule_at ? new Date(dto.schedule_at) : null,
        sender: { connect: { id: adminId } },
        tenant: dto.segment.tenant_id ? { connect: { id: dto.segment.tenant_id } } : undefined,
      },
    });

    if (!dto.schedule_at || new Date(dto.schedule_at) <= new Date()) {
      // Dispatch immediately
      await this.fanoutQueue.add('broadcast', {
        campaign_id: broadcast.id,
        target,
        channels: dto.channels || ['PUSH'],
        title: dto.title,
        body: dto.body,
        data: dto.data || {},
        segment_type: dto.segment.type,
        deep_link: dto.deep_link ?? null,
      });
      return { broadcast_id: broadcast.id, status: 'QUEUED' };
    } else {
      // Schedule
      await this.fanoutQueue.add('broadcast', {
        campaign_id: broadcast.id,
        target,
        channels: dto.channels || ['PUSH'],
        title: dto.title,
        body: dto.body,
        data: dto.data || {},
        segment_type: dto.segment.type,
        deep_link: dto.deep_link ?? null,
      }, {
        delay: new Date(dto.schedule_at).getTime() - Date.now(),
      });
      return { broadcast_id: broadcast.id, status: 'SCHEDULED' };
    }
  }

  async listBroadcasts(params: { status?: string; from?: string; to?: string; page?: number; limit?: number }) {
    const page = params.page || 1;
    const limit = Math.min(params.limit || 50, 200);
    const skip = (page - 1) * limit;

    const where: any = {};
    if (params.from || params.to) {
      where.sent_at = {};
      if (params.from) where.sent_at.gte = new Date(params.from);
      if (params.to) where.sent_at.lte = new Date(params.to);
    }

    const [rows, total] = await Promise.all([
      this.prisma.notificationBroadcast.findMany({
        where,
        orderBy: { created_at: 'desc' },
        skip,
        take: limit,
        include: {
          sender: { select: { full_name: true } },
          _count: {
            select: { delivery_logs: true }
          }
        }
      }),
      this.prisma.notificationBroadcast.count({ where }),
    ]);

    const data = await Promise.all(rows.map(async (row) => {
      const delivered_count = await this.prisma.notificationDeliveryLog.count({
        where: { broadcast_id: row.id, delivered: true }
      });
      const opened_count = await this.prisma.notificationDeliveryLog.count({
        where: { broadcast_id: row.id, opened: true }
      });

      return {
        id: row.id,
        title: row.title,
        segment_type: row.segment_type,
        sent_by: row.sender?.full_name,
        sent_at: row.sent_at,
        total_sent: row.total_sent,
        delivered_count,
        opened_count,
        delivery_rate_pct: row.total_sent > 0 ? (delivered_count / row.total_sent) * 100 : 0,
        ctr_pct: delivered_count > 0 ? (opened_count / delivered_count) * 100 : 0,
      };
    }));

    return { data, total, page, limit };
  }

  async getBroadcastStats(id: string) {
    const broadcast = await this.prisma.notificationBroadcast.findUnique({
      where: { id },
    });

    if (!broadcast) throw new BadRequestException('Broadcast not found');

    const logs = await this.prisma.notificationDeliveryLog.findMany({
      where: { broadcast_id: id },
    });

    const delivered = logs.filter(l => l.delivered).length;
    const opened = logs.filter(l => l.opened).length;
    const failed = logs.filter(l => !l.delivered).length;
    const ctr_percent = delivered > 0 ? (opened / delivered) * 100 : 0;

    // Group by channel
    const by_channel: Record<string, any> = {};
    const channels = ['PUSH', 'EMAIL', 'SMS'];
    
    for (const ch of channels) {
      const chLogs = logs.filter(l => (l as any).channel === ch);
      if (chLogs.length > 0) {
        by_channel[ch] = {
          sent: chLogs.length,
          delivered: chLogs.filter(l => l.delivered).length,
          opened: chLogs.filter(l => l.opened).length,
        };
      }
    }

    return {
      broadcast_id: broadcast.id,
      title: broadcast.title,
      sent: broadcast.total_sent,
      delivered,
      failed,
      opened,
      ctr_percent,
      by_channel,
      error_samples: logs.filter(l => l.error).map(l => l.error).slice(0, 5)
    };
  }

  async getTargetCount(params: { type: string; tenant_id?: string; vendor_id?: string; role?: string, channels?: string[] }) {
    const where: any = {};
    const channels = params.channels || ['PUSH'];

    if (params.type === 'SPECIFIC_TENANT') {
      if (!params.tenant_id) throw new BadRequestException('tenant_id required');
      where.tenant_id = params.tenant_id;
    } else if (params.type === 'SPECIFIC_VENDOR') {
      if (!params.vendor_id) throw new BadRequestException('vendor_id required');
      where.vendor_profile = { id: params.vendor_id };
    }

    if (params.role) {
      where.role = params.role;
    }

    const count = await this.prisma.user.count({ where });
    
    // Estimated reach based on users having valid identifiers for selected channels
    const reachConditions: any[] = [];
    if (channels.includes('PUSH')) reachConditions.push({ device_tokens: { some: {} } });
    if (channels.includes('EMAIL')) reachConditions.push({ email: { not: null } });
    if (channels.includes('SMS')) reachConditions.push({ phone: { not: '' } });

    const reachedCount = await this.prisma.user.count({
      where: {
        ...where,
        OR: reachConditions.length > 0 ? reachConditions : undefined,
      }
    });

    const reach_percent = count > 0 ? (reachedCount / count) * 100 : 0;

    return { 
      total_targets: count, 
      estimated_reach_count: reachedCount,
      estimated_reach_percent: parseFloat(reach_percent.toFixed(1))
    };
  }

  async deleteBroadcast(id: string) {
    const broadcast = await this.prisma.notificationBroadcast.findUnique({
      where: { id },
    });

    if (!broadcast) throw new BadRequestException('Broadcast not found');

    // Due to onDelete: Cascade, notification_delivery_logs will be deleted automatically
    await this.prisma.notificationBroadcast.delete({
      where: { id },
    });

    return { success: true, message: 'Broadcast permanently deleted' };
  }
}
