import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { OrderStatus } from '@prisma/client';

export interface OrderStatusChangeJob {
  order_id: string;
  new_status: OrderStatus;
  changed_by_role: string;
  note?: string;
}

@Processor('order-status-change')
export class OrderStatusChangeProcessor {
  private readonly logger = new Logger(OrderStatusChangeProcessor.name);

  constructor(private readonly prisma: PrismaService) {}

  @Process()
  async handle(job: Job<OrderStatusChangeJob>): Promise<void> {
    // TODO: Phase 4 (Shreyas)
    // 1. Append OrderStatusHistory row
    // 2. Emit statusUpdate via OrdersGateway
    // 3. Fan-out FCM to user device tokens
    // 4. Log NotificationLog entry
    this.logger.log(`Order ${job.data.order_id} status → ${job.data.new_status}`);
  }
}
