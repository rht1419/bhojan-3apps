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

  @Process()
  async handle(job: Job<NotificationFanoutJob>): Promise<void> {
    // TODO: Phase 8 (Shreyas)
    // target format: "ALL" | "TENANT:{id}" | "VENDOR:{id}" | "SEGMENT:{tag}"
    // 1. Resolve target to list of DeviceToken fcm_tokens
    // 2. Batch-send via FCM multicast (max 500 per batch)
    // 3. Increment BroadcastCampaign.sent_count
    // 4. Log NotificationLog entries for each recipient
    this.logger.log(`Fanout campaign ${job.data.campaign_id} → target: ${job.data.target}`);
  }
}
