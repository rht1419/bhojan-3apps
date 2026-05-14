import { Process, Processor } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';

@Processor('inventory-sync')
export class InventorySyncProcessor {
  private readonly logger = new Logger(InventorySyncProcessor.name);

  constructor(private prisma: PrismaService) {}

  @Process('sync')
  async handleSync(job: Job) {
    this.logger.log(`Processing inventory sync job ${job.id}...`);
    // Logic will be implemented soon
    return { success: true };
  }
}
