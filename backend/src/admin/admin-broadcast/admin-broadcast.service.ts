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
        title: dto.title,
        body: dto.body,
        data: dto.data || {},
      });
      return { broadcast_id: broadcast.id, status: 'QUEUED' };
    } else {
      // Schedule
      await this.fanoutQueue.add('broadcast', {
        campaign_id: broadcast.id,
        target,
        title: dto.title,
        body: dto.body,
        data: dto.data || {},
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

    const delivered = await this.prisma.notificationDeliveryLog.count({
      where: { broadcast_id: id, delivered: true },
    });
    
    const opened = await this.prisma.notificationDeliveryLog.count({
      where: { broadcast_id: id, opened: true },
    });

    const failed = await this.prisma.notificationDeliveryLog.count({
      where: { broadcast_id: id, delivered: false },
    });

    const ctr_percent = delivered > 0 ? (opened / delivered) * 100 : 0;

    return {
      broadcast_id: broadcast.id,
      title: broadcast.title,
      sent: broadcast.total_sent,
      delivered,
      failed,
      opened,
      ctr_percent,
      // Grouping by channel is not trivial since we don't store channel in log. We just default to PUSH.
      by_channel: {
        PUSH: { sent: broadcast.total_sent, delivered, opened }
      },
      error_samples: []
    };
  }
}
