import {
    Injectable,
    Logger,
    ForbiddenException,
} from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import { DiscoveryAnalyticsQueryDto } from '../dto/discovery-analytics-query.dto.js';

@Injectable()
export class AdminDiscoveryAnalyticsService {
    private readonly logger = new Logger(AdminDiscoveryAnalyticsService.name);

    constructor(private prisma: PrismaService) { }

    // ── EP-93: Aggregate discovery analytics ──────────────────────────────────

    async getAnalytics(query: DiscoveryAnalyticsQueryDto, userRole: string) {
        const { tenant_id, from, to } = query;
        const fromDate = new Date(from);
        const toDate = new Date(to);
        // Set toDate to end of day
        toDate.setHours(23, 59, 59, 999);

        // If no tenant_id, only SUPER_ADMIN can see all tenants
        if (!tenant_id && userRole !== 'SUPER_ADMIN') {
            throw new ForbiddenException({
                code: 'PERMISSION_DENIED',
                message: 'Only SUPER_ADMIN can query across all tenants.',
            });
        }

        // Favourites added in range
        const favouritesAdded = await this.prisma.userFavourite.count({
            where: {
                created_at: { gte: fromDate, lte: toDate },
                ...(tenant_id ? { user: { tenant_id } } : {}),
            },
        });

        // Promotion impressions & clicks
        const promotionWhere = {
            created_at: { gte: fromDate, lte: toDate },
            ...(tenant_id ? { promotion: { tenant_id } } : {}),
        };

        const promotionImpressions = await this.prisma.promotionEvent.count({
            where: { ...promotionWhere, event_type: 'IMPRESSION' },
        });

        const promotionClicks = await this.prisma.promotionEvent.count({
            where: { ...promotionWhere, event_type: 'CLICK' },
        });

        const promotionCtr = promotionImpressions > 0
            ? Math.round((promotionClicks / promotionImpressions) * 100 * 10) / 10
            : 0;

        // Top vendors by rating count in range
        const topVendorsRaw = await this.prisma.vendorRating.groupBy({
            by: ['vendor_id'],
            where: {
                created_at: { gte: fromDate, lte: toDate },
                is_hidden: false,
                ...(tenant_id ? { vendor: { tenant_mappings: { some: { tenant_id } } } } : {}),
            },
            _count: { id: true },
            orderBy: { _count: { id: 'desc' } },
            take: 5,
        });

        // Fetch vendor names
        const vendorIds = topVendorsRaw.map((v) => v.vendor_id);
        const vendors = await this.prisma.vendorProfile.findMany({
            where: { id: { in: vendorIds } },
            select: { id: true, business_name: true },
        });
        const vendorMap = new Map(vendors.map((v) => [v.id, v.business_name]));

        const topVendors = topVendorsRaw.map((v) => ({
            vendor_profile_id: v.vendor_id,
            business_name: vendorMap.get(v.vendor_id) ?? 'Unknown',
            order_count: v._count.id,
        }));

        // Repeat vendor sessions: users who favourited more than one vendor
        const repeatVendorSessions = await this.prisma.userFavourite.groupBy({
            by: ['user_id'],
            where: {
                created_at: { gte: fromDate, lte: toDate },
                ...(tenant_id ? { user: { tenant_id } } : {}),
            },
            having: {
                user_id: { _count: { gt: 1 } },
            },
        });

        return {
            tenant_id: tenant_id ?? 'all',
            period: { from, to },
            favourites_added: favouritesAdded,
            repeat_vendor_sessions: repeatVendorSessions.length,
            promotion_impressions: promotionImpressions,
            promotion_clicks: promotionClicks,
            promotion_ctr_percent: promotionCtr,
            top_vendors: topVendors,
        };
    }

    // ── EP-94: Export analytics as CSV ─────────────────────────────────────────

    async exportAnalyticsCsv(query: DiscoveryAnalyticsQueryDto, userRole: string): Promise<string> {
        const data = await this.getAnalytics(query, userRole);

        const lines: string[] = [];

        // Summary section
        lines.push('Discovery Analytics Report');
        lines.push(`Tenant,${data.tenant_id}`);
        lines.push(`Period,${data.period.from} to ${data.period.to}`);
        lines.push('');
        lines.push('Metric,Value');
        lines.push(`Favourites Added,${data.favourites_added}`);
        lines.push(`Repeat Vendor Sessions,${data.repeat_vendor_sessions}`);
        lines.push(`Promotion Impressions,${data.promotion_impressions}`);
        lines.push(`Promotion Clicks,${data.promotion_clicks}`);
        lines.push(`Promotion CTR %,${data.promotion_ctr_percent}`);
        lines.push('');

        // Top vendors section
        lines.push('Top Vendors');
        lines.push('Vendor Profile ID,Business Name,Order Count');
        for (const v of data.top_vendors) {
            lines.push(`${v.vendor_profile_id},"${v.business_name}",${v.order_count}`);
        }

        return lines.join('\n');
    }
}
