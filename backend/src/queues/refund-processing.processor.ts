import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';

export interface RefundProcessingJob {
  order_id: string;
  user_id: string;
  amount: number;
  reason: string;
  initiated_by: 'VENDOR' | 'ADMIN';
}

@Processor('refund-processing')
export class RefundProcessingProcessor {
  private readonly logger = new Logger(RefundProcessingProcessor.name);

  constructor(private readonly prisma: PrismaService) {}

  @Process()
  async handle(job: Job<RefundProcessingJob>): Promise<void> {
    // TODO: Phase 9 (Shreyas)
    // 1. Credit user wallet: WalletTransaction type = REFUND
    // 2. Update Order.refund_status
    // 3. Send FCM refund confirmation to user
    // 4. Log NotificationLog entry
    this.logger.log(`Processing refund of ₹${job.data.amount} for order ${job.data.order_id}`);
  }
}
