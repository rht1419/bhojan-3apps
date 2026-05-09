import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { FcmService } from '../notifications/fcm.service.js';

export interface NotificationFanoutJob {
  campaign_id: string;
  target: string;
  title: string;
  body: string;
  data?: Record<string, string>;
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
    const { campaign_id, target, title, body, data } = job.data;

    try {
      // 1. Resolve target to users and their device tokens
      let tokens: { fcm_token: string; user_id: string }[] = [];

      if (target === 'ALL') {
        tokens = await this.prisma.deviceToken.findMany({
          where: { app_type: 'USER' },
          select: { fcm_token: true, user_id: true },
        });
      } else if (target === 'ALL_VENDORS') {
        tokens = await this.prisma.deviceToken.findMany({
          where: { app_type: 'VENDOR' },
          select: { fcm_token: true, user_id: true },
        });
      } else if (target.startsWith('TENANT:')) {
        const tenant_id = target.split(':')[1];
        tokens = await this.prisma.deviceToken.findMany({
          where: { 
            app_type: 'USER',
            user: { tenant_id }
          },
          select: { fcm_token: true, user_id: true },
        });
      } else if (target.startsWith('VENDOR:')) {
        const vendor_id = target.split(':')[1];
        tokens = await this.prisma.deviceToken.findMany({
          where: { 
            app_type: 'VENDOR',
            user: { vendor_profile: { id: vendor_id } }
          },
          select: { fcm_token: true, user_id: true },
        });
      }

      if (tokens.length === 0) {
        this.logger.warn(`Campaign ${campaign_id} target ${target} resolved to 0 tokens.`);
        return;
      }

      // 2. Batch send FCM (max 500 per batch)
      const batchSize = 500;
      let totalSent = 0;

      for (let i = 0; i < tokens.length; i += batchSize) {
        const batch = tokens.slice(i, i + batchSize);
        const fcmTokens = batch.map(t => t.fcm_token);
        
        try {
          await this.fcm.sendToTokens(fcmTokens, { title, body, data });
        } catch (fcmError) {
          this.logger.error(`Batch send failed for campaign ${campaign_id}: ${fcmError.message}`);
          // Continue to log attempted deliveries even if some fail
        }

        totalSent += batch.length;

        // 3. Create delivery logs and notification logs
        const deliveryLogs = batch.map(t => ({
          broadcast_id: campaign_id,
          user_id: t.user_id,
          fcm_token: t.fcm_token,
          delivered: true,
        }));

        const notificationLogs = batch.map(t => ({
          user_id: t.user_id,
          title,
          body,
          type: 'BROADCAST',
          data: { ...(data || {}), broadcast_id: campaign_id },
        }));

        await this.prisma.notificationDeliveryLog.createMany({ data: deliveryLogs });
        await this.prisma.notificationLog.createMany({ data: notificationLogs });
      }

      // 4. Update campaign stats
      await this.prisma.notificationBroadcast.update({
        where: { id: campaign_id },
        data: { 
          total_sent: { increment: totalSent },
          sent_at: new Date(),
        },
      });

      this.logger.log(`Fanout campaign ${campaign_id} completed. Sent to ${totalSent} users.`);
    } catch (error) {
      this.logger.error(`Fanout campaign ${campaign_id} failed: ${error.message}`);
      throw error;
    }
  }
}

