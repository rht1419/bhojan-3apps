import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { FcmService } from '../notifications/fcm.service.js';

export interface VendorPreOrderAlertJob {
  vendor_profile_id: string;
  holiday_date: string;
  affected_order_count: number;
}

@Processor('vendor-pre-order-alert')
export class VendorPreOrderAlertProcessor {
  private readonly logger = new Logger(VendorPreOrderAlertProcessor.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly fcm: FcmService,
  ) {}

  @Process('alert')
  async handle(job: Job<VendorPreOrderAlertJob>): Promise<void> {
    const { vendor_profile_id, holiday_date, affected_order_count } = job.data;

    try {
      // 1. Fetch vendor profile and user tokens
      const vendor = await this.prisma.vendorProfile.findUnique({
        where: { id: vendor_profile_id },
        include: {
          user: {
            include: {
              device_tokens: {
                where: { app_type: 'VENDOR' }
              }
            }
          }
        }
      });

      if (!vendor || !vendor.user) {
        this.logger.error(`Vendor or user not found for profile ${vendor_profile_id}`);
        return;
      }

      const tokens = vendor.user.device_tokens.map(t => t.fcm_token);
      const title = 'Pre-order Conflict Alert';
      const body = `You have ${affected_order_count} pre-orders for ${holiday_date} which is marked as a holiday. These orders will not be fulfilled.`;

      // 2. Send FCM
      if (tokens.length > 0) {
        await this.fcm.sendToTokens(tokens, {
          title,
          body,
          data: { type: 'HOLIDAY_CONFLICT', holiday_date }
        });
      }

      // 3. Log Notification
      await this.prisma.notificationLog.create({
        data: {
          user_id: vendor.user.id,
          title,
          body,
          type: 'VENDOR_ALERT',
        }
      });

      this.logger.log(`Pre-order alert sent to vendor ${vendor_profile_id} for ${holiday_date}`);
    } catch (error) {
      this.logger.error(`Failed to process pre-order alert for vendor ${vendor_profile_id}: ${error.message}`);
      throw error;
    }
  }
}
