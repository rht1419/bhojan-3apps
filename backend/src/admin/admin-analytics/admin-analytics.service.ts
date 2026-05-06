import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';

@Injectable()
export class AdminAnalyticsService {
  constructor(private readonly prisma: PrismaService) {}

  async getRecurringSummary(from?: string, to?: string) {
    // TODO: EP-160 (Nandan) — aggregate RecurringOrder stats:
    // active_count, paused_count, cancelled_count, total_orders_generated, avg_frequency
    // grouped by tenant_id, optionally filtered by date range
  }
}
