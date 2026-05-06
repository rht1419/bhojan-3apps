import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';

export interface VendorAutoStatusJob {
  type: 'AUTO_REJECT' | 'PAUSE_RESUME';
  order_id?: string;
  vendor_profile_id?: string;
}

@Processor('vendor-auto-status')
export class VendorAutoStatusProcessor {
  private readonly logger = new Logger(VendorAutoStatusProcessor.name);

  constructor(private readonly prisma: PrismaService) {}

  @Process()
  async handle(job: Job<VendorAutoStatusJob>): Promise<void> {
    if (job.data.type === 'AUTO_REJECT') {
      // TODO: Nandan — EP-136 cron side
      // If order still PENDING after vendor timeout window:
      // auto-reject, enqueue refund-processing, notify user
      this.logger.log(`Auto-rejecting order ${job.data.order_id} (vendor timeout)`);
    } else if (job.data.type === 'PAUSE_RESUME') {
      // TODO: Nandan — scheduled resume after pause_until expires
      // Set VendorSettings.is_accepting_orders = true, clear pause_until
      this.logger.log(`Auto-resuming vendor ${job.data.vendor_profile_id} after pause`);
    }
  }
}
