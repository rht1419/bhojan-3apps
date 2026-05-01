import {
    Controller,
    Get,
    Query,
    Res,
    HttpCode,
    HttpStatus,
    UseGuards,
} from '@nestjs/common';
import type { Response } from 'express';
import { AdminDiscoveryAnalyticsService } from '../services/admin-discovery-analytics.service.js';
import { DiscoveryAnalyticsQueryDto } from '../dto/discovery-analytics-query.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('admin/discovery/analytics')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
export class AdminDiscoveryAnalyticsController {
    constructor(private analytics: AdminDiscoveryAnalyticsService) { }

    // EP-93
    @Get()
    @HttpCode(HttpStatus.OK)
    getAnalytics(
        @Query() query: DiscoveryAnalyticsQueryDto,
        @CurrentUser() user: JwtPayload,
    ) {
        return this.analytics.getAnalytics(query, user.role);
    }

    // EP-94
    @Get('export')
    async exportAnalytics(
        @Query() query: DiscoveryAnalyticsQueryDto,
        @CurrentUser() user: JwtPayload,
        @Res() res: Response,
    ) {
        const csv = await this.analytics.exportAnalyticsCsv(query, user.role);

        const tenantLabel = query.tenant_id ?? 'all';
        const dateLabel = new Date().toISOString().slice(0, 10);
        const filename = `discovery_analytics_${tenantLabel}_${dateLabel}.csv`;

        res.setHeader('Content-Type', 'text/csv');
        res.setHeader('Content-Disposition', `attachment; filename="${filename}"`);
        res.send(csv);
    }
}
