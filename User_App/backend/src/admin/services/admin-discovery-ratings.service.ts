import {
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AuditAction, AuditModule } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';
import { AuditService } from '../../audit/services/audit.service.js';

@Injectable()
export class AdminDiscoveryRatingsService {
  constructor(
    private prisma: PrismaService,
    private redis: RedisService,
    private audit: AuditService,
  ) {}

  async listAllRatings(tenantId?: string, isHidden?: boolean) {
    const ratings = await this.prisma.vendorRating.findMany({
      where: {
        ...(isHidden !== undefined ? { is_hidden: isHidden } : {}),
        ...(tenantId ? {
          vendor: {
            tenant_mappings: {
              some: { tenant_id: tenantId }
            }
          }
        } : {}),
      },
      orderBy: { created_at: 'desc' },
      include: {
        vendor: { select: { business_name: true } },
        user: { select: { full_name: true } },
        _count: { select: { flags: true } },
      },
    });

    return (ratings as any[]).map((r) => ({
      id: r.id,
      vendor_name: r.vendor.business_name,
      user_name: r.user ? r.user.full_name : 'Anonymous',
      rating: r.rating,
      review_text: r.review,
      is_hidden: r.is_hidden,
      hidden_reason: r.hidden_reason,
      flag_count: r._count.flags,
      created_at: r.created_at,
    }));
  }

  // EP-90
  async getFlaggedRatings() {
    const flags = await this.prisma.ratingFlag.findMany({
      orderBy: { created_at: 'desc' },
      select: {
        id: true,
        reason: true,
        created_at: true,
        user: {
          select: {
            email: true,
          },
        },
        rating: {
          select: {
            id: true,
            rating: true,
            review: true,
            vendor: {
              select: {
                business_name: true,
              },
            },
          },
        },
      },
    });

    return flags.map((flag) => ({
      flag_id: flag.id,
      rating_id: flag.rating.id,
      rating: flag.rating.rating,
      review: flag.rating.review,
      vendor_name: flag.rating.vendor.business_name,
      flagged_by: flag.user.email,
      reason: flag.reason,
      flagged_at: flag.created_at,
    }));
  }

  // EP-91
  async moderateRating(
    ratingId: string,
    isHidden: boolean,
    hiddenReason: string | undefined,
    moderatorId: string,
  ) {
    const rating = await this.prisma.vendorRating.findUnique({
      where: { id: ratingId },
      select: { id: true, vendor_id: true },
    });
    if (!rating) {
      throw new NotFoundException({ code: 'RATING_NOT_FOUND', message: 'Rating not found.' });
    }

    await this.prisma.vendorRating.update({
      where: { id: ratingId },
      data: {
        is_hidden: isHidden,
        hidden_reason: isHidden ? hiddenReason ?? null : null,
        hidden_by: isHidden ? moderatorId : null,
        hidden_at: isHidden ? new Date() : null,
      },
    });

    await this.recomputeVendorRating(rating.vendor_id);

    await this.audit.log({
      userId: moderatorId,
      action: AuditAction.RATING_MODERATED,
      module: AuditModule.RATINGS,
      targetId: ratingId,
      metadata: { is_hidden: isHidden, hidden_reason: hiddenReason ?? null },
    });

    return { success: true };
  }

  // EP-92
  async getVendorRatingSummary(vendorId: string) {
    const vendor = await this.prisma.vendorProfile.findUnique({
      where: { id: vendorId },
      select: { id: true, avg_rating: true, rating_count: true },
    });
    if (!vendor) {
      throw new NotFoundException({ code: 'VENDOR_NOT_FOUND', message: 'Vendor not found.' });
    }

    const hiddenCount = await this.prisma.vendorRating.count({
      where: { vendor_id: vendorId, is_hidden: true },
    });

    const grouped = await this.prisma.vendorRating.groupBy({
      by: ['rating'],
      where: { vendor_id: vendorId, is_hidden: false },
      _count: { rating: true },
    });

    const breakdown: Record<string, number> = { '5': 0, '4': 0, '3': 0, '2': 0, '1': 0 };
    for (const g of grouped) {
      breakdown[String(g.rating)] = g._count.rating;
    }

    return {
      vendor_id: vendor.id,
      avg_rating: Number(vendor.avg_rating),
      total_ratings: vendor.rating_count,
      hidden_count: hiddenCount,
      breakdown,
    };
  }

  private async recomputeVendorRating(vendorId: string) {
    const agg = await this.prisma.vendorRating.aggregate({
      where: { vendor_id: vendorId, is_hidden: false },
      _avg: { rating: true },
      _count: { rating: true },
    });

    await this.prisma.vendorProfile.update({
      where: { id: vendorId },
      data: {
        avg_rating: agg._avg.rating ?? 0,
        rating_count: agg._count.rating,
      },
    });

    await this.redis.del(`ratings:vendor:summary:${vendorId}`);
  }
}

