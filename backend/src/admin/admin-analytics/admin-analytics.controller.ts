import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { Role } from '@prisma/client';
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
}
