import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';

export interface OrderDispatchJob {
  order_id: string;
  vendor_profile_id: string;
}

@Processor('order-dispatch')
export class OrderDispatchProcessor {
  private readonly logger = new Logger(OrderDispatchProcessor.name);

  constructor(private readonly prisma: PrismaService) {}

  @Process()
  async handle(job: Job<OrderDispatchJob>): Promise<void> {
    // TODO: Phase 3 (Shreyas)
    // 1. Fetch order with vendor info
    // 2. Emit newOrder event via VendorGateway
    // 3. Send FCM push to vendor device tokens
    // 4. Set auto-reject timer (enqueue vendor-auto-status job with delay)
    this.logger.log(`Dispatching order ${job.data.order_id} to vendor ${job.data.vendor_profile_id}`);
  }
}
