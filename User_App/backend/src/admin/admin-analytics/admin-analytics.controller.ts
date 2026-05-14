import { Controller, Get, Query, UseGuards, Res } from '@nestjs/common';
import { Role } from '@prisma/client';
import * as express from 'express';
import { AdminAnalyticsService } from './admin-analytics.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';

// EP-160 GET /admin/analytics/recurring-summary (Nandan)

@Controller('admin/analytics')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
export class AdminAnalyticsController {
  constructor(private readonly adminAnalyticsService: AdminAnalyticsService) {}

  @Get('recurring-summary')
  getRecurringSummary(@Query('from') from?: string, @Query('to') to?: string) {
    return this.adminAnalyticsService.getRecurringSummary(from, to);
  }

  @Get('notifications')
  getNotificationAnalytics(
    @Query('tenantId') tenantId?: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
  ) {
    return this.adminAnalyticsService.getNotificationAnalytics(tenantId, from, to);
  }

  @Get('notifications/export')
  async exportNotificationAnalytics(
    @Res() res: express.Response,
    @Query('tenantId') tenantId?: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
  ) {
    const csv = await this.adminAnalyticsService.exportNotificationAnalyticsCsv(tenantId, from, to);
    const dateLabel = new Date().toISOString().split('T')[0];
    
    res.setHeader('Content-Type', 'text/csv');
    res.setHeader('Content-Disposition', `attachment; filename=notification_analytics_${dateLabel}.csv`);
    res.send(csv);
  }
}
