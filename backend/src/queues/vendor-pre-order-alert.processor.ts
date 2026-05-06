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

  @Process()
  async handle(job: Job<VendorPreOrderAlertJob>): Promise<void> {
    // TODO: Phase 10 (Shreyas)
    // Triggered when vendor creates a holiday that conflicts with scheduled pre-orders
    // 1. Fetch vendor device tokens
    // 2. Send FCM alert: "{N} pre-orders exist for {date} — they will not be fulfilled"
    // 3. Log NotificationLog for vendor
    this.logger.log(
      `Pre-order alert: vendor ${job.data.vendor_profile_id} has ${job.data.affected_order_count} orders on ${job.data.holiday_date}`,
    );
  }
}
