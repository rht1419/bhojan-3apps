import { Controller, Get, Query } from '@nestjs/common';
import { AdminAnalyticsService } from './admin-analytics.service.js';

// EP-160 GET /admin/analytics/recurring-summary (Nandan)

@Controller('admin/analytics')
export class AdminAnalyticsController {
  constructor(private readonly adminAnalyticsService: AdminAnalyticsService) {}

  @Get('recurring-summary')
  getRecurringSummary(@Query('from') from?: string, @Query('to') to?: string) {
    return this.adminAnalyticsService.getRecurringSummary(from, to);
  }
}
