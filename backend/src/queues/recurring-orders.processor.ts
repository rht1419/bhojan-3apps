import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';

export interface RecurringOrdersJob {
  recurring_order_id: string;
}

@Processor('recurring-orders')
export class RecurringOrdersProcessor {
  private readonly logger = new Logger(RecurringOrdersProcessor.name);

  constructor(private readonly prisma: PrismaService) {}

  @Process()
  async handle(job: Job<RecurringOrdersJob>): Promise<void> {
    // TODO: Nandan — core recurring order materialisation
    // 1. Load RecurringOrder, verify status = ACTIVE and not paused
    // 2. Check vendor holiday for today — skip if holiday exists
    // 3. Call OrdersService.createOrder() with cart snapshot
    // 4. Compute next_order_at via computeNextOrderAt(frequency, current)
    // 5. Update RecurringOrder.next_order_at
    // 6. Re-enqueue this job for next_order_at (delayed)
    this.logger.log(`Materialising recurring order ${job.data.recurring_order_id}`);
  }
}
