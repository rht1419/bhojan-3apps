import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { AppType, Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service.js';
import { FcmService } from '../notifications/fcm.service.js';

export interface NotificationFanoutJob {
  campaign_id: string;
  target: string;
  channels: string[];
  title: string;
  body: string;
  data?: Record<string, unknown>;
  segment_type: string;
  deep_link?: string | null;
}

@Processor('notification-fanout')
export class NotificationFanoutProcessor {
  private readonly logger = new Logger(NotificationFanoutProcessor.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly fcm: FcmService,
  ) {}

  @Process('broadcast')
  async handle(job: Job<NotificationFanoutJob>): Promise<void> {
    const { campaign_id, target, channels, title, body, data, segment_type, deep_link } = job.data;

    try {
      const inboxPayload = {
        ...(data ?? {}),
        broadcast_id: campaign_id,
        ...(deep_link ? { deep_link } : {}),
      } as Prisma.InputJsonValue;

      // 1. Resolve target to users
      const where: any = {};
      if (segment_type === 'SPECIFIC_TENANT') {
        where.tenant_id = target.split(':')[1];
      } else if (segment_type === 'SPECIFIC_VENDOR') {
        where.vendor_profile = { id: target.split(':')[1] };
      } else if (target === 'ALL_VENDORS') {
        where.role = 'VENDOR';
      }
      // If target is 'ALL', where is empty (all users)

      const vendorAudience = target === 'ALL_VENDORS';
      const tokenAppType: AppType = vendorAudience ? AppType.VENDOR : AppType.USER;

      const users = await this.prisma.user.findMany({
        where,
        include: {
          device_tokens: {
            where: { app_type: tokenAppType },
          },
        },
      });

      if (users.length === 0) {
        this.logger.warn(`Campaign ${campaign_id} target ${target} resolved to 0 users.`);
        return;
      }

      // In-app notification history: one row per targeted user (not tied to PUSH tokens).
      // Previously logs were only inserted for the first channel's batch (e.g. PUSH recipients),
      // so users without FCM tokens never saw admin broadcasts in the app.
      const inboxBatchSize = 500;
      for (let i = 0; i < users.length; i += inboxBatchSize) {
        const slice = users.slice(i, i + inboxBatchSize);
        await this.prisma.notificationLog.createMany({
          data: slice.map((u) => ({
            user_id: u.id,
            title,
            body,
            type: 'BROADCAST',
            data: inboxPayload,
          })),
        });
      }

      const consumerIds = vendorAudience ? [] : users.map((u) => u.id);
      const prefMap = new Map<string, boolean>();
      if (consumerIds.length > 0) {
        const prefs = await this.prisma.userNotificationPref.findMany({
          where: { user_id: { in: consumerIds } },
          select: { user_id: true, push_broadcasts: true },
        });
        for (const p of prefs) {
          prefMap.set(p.user_id, p.push_broadcasts);
        }
      }

      let totalSentOverall = 0;

      // 3. Process each channel
      for (const channel of channels) {
        let targets: { user_id: string; fcm_token?: string; recipient?: string }[] = [];

        if (channel === 'PUSH') {
          targets = users
            .filter((u) => {
              if (vendorAudience) return u.device_tokens.length > 0;
              return (prefMap.get(u.id) ?? true) && u.device_tokens.length > 0;
            })
            .flatMap((u) =>
              u.device_tokens.map((t) => ({
                user_id: u.id,
                fcm_token: t.fcm_token,
              })),
            );
        } else if (channel === 'EMAIL') {
          targets = users
            .filter(u => !!u.email)
            .map(u => ({ user_id: u.id, recipient: u.email! }));
        } else if (channel === 'SMS') {
          targets = users
            .filter(u => !!u.phone)
            .map(u => ({ user_id: u.id, recipient: u.phone! }));
        }

        if (targets.length === 0) continue;

        const batchSize = 100;
        for (let i = 0; i < targets.length; i += batchSize) {
          const batch = targets.slice(i, i + batchSize);
          
          if (channel === 'PUSH') {
            const fcmTokens = batch.map(t => (t as any).fcm_token).filter((t): t is string => !!t);
            const pushData: Record<string, string> = {};
            if (inboxPayload !== null && typeof inboxPayload === 'object' && !Array.isArray(inboxPayload)) {
              for (const [k, v] of Object.entries(inboxPayload as Record<string, unknown>)) {
                if (v === undefined || v === null) continue;
                pushData[k] = typeof v === 'string' ? v : JSON.stringify(v);
              }
            }
            try {
              await this.fcm.sendToTokens(fcmTokens, { title, body, data: pushData });
            } catch (e: any) {
              this.logger.error(`FCM batch failed: ${e.message}`);
            }
          } else {
            // SIMULATED: Actually send Email/SMS here via external provider
            this.logger.log(`Simulating ${channel} delivery to ${batch.length} recipients`);
          }

          // Create delivery logs
          const deliveryLogs = batch.map(t => ({
            broadcast_id: campaign_id,
            user_id: t.user_id,
            fcm_token: t.fcm_token || undefined,
            channel: channel,
            delivered: true, // Mark as delivered for simulated or attempted
          }));

          await this.prisma.notificationDeliveryLog.createMany({ data: deliveryLogs as any });

          totalSentOverall += batch.length;
        }
      }

      // 4. Update campaign stats
      await this.prisma.notificationBroadcast.update({
        where: { id: campaign_id },
        data: { 
          total_sent: { increment: totalSentOverall },
          sent_at: new Date(),
        },
      });

      this.logger.log(`Fanout campaign ${campaign_id} completed. Total attempts: ${totalSentOverall}`);
    } catch (error) {
      this.logger.error(`Fanout campaign ${campaign_id} failed: ${error instanceof Error ? error.message : String(error)}`);
      throw error;
    }
  }
}

