import {
    Injectable,
    Logger,
    NotFoundException,
    BadRequestException,
    ForbiddenException,
} from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';
import { CreateRatingDto } from '../dto/create-rating.dto.js';
import { VendorReviewsQueryDto } from '../dto/vendor-reviews-query.dto.js';

const RATINGS_CACHE_TTL = 300; // 5 minutes
const REVIEWS_PAGE_SIZE = 10;

@Injectable()
export class RatingsService {
    private readonly logger = new Logger(RatingsService.name);

    constructor(
        private prisma: PrismaService,
        private redis: RedisService,
    ) { }

    // ── EP-68: Submit rating (upsert) ─────────────────────────────────────────

    async submitRating(userId: string, orderId: string, dto: CreateRatingDto) {
        const order = await this.prisma.order.findUnique({
            where: { id: orderId },
            select: { user_id: true, vendor_id: true, status: true },
        });
        if (!order) {
            throw new NotFoundException({ code: 'ORDER_NOT_FOUND', message: 'Order not found.' });
        }
        if (order.user_id !== userId) {
            throw new ForbiddenException({ code: 'ACCESS_DENIED', message: 'Cannot rate this order.' });
        }
        if (order.status !== 'COMPLETED') {
            throw new BadRequestException({
                code: 'ORDER_NOT_COMPLETED',
                message: 'Only completed orders can be rated.',
            });
        }

        const vendorProfileId = dto.vendor_profile_id ?? order.vendor_id;

        const vendor = await this.prisma.vendorProfile.findUnique({
            where: { id: vendorProfileId },
            select: { id: true },
        });
        if (!vendor) {
            throw new NotFoundException({ code: 'VENDOR_NOT_FOUND', message: 'Vendor not found.' });
        }

        const rating = await this.prisma.vendorRating.upsert({
            where: {
                order_id: orderId,
            },
            create: {
                user_id: userId,
                vendor_id: vendorProfileId,
                order_id: orderId,
                rating: dto.rating,
                review: dto.review ?? null,
            },
            update: {
                rating: dto.rating,
                review: dto.review ?? null,
            },
        });

        await this.recomputeVendorRating(vendorProfileId);
        await this.redis.del(`ratings:user:${userId}`);

        return { success: true, rating_id: rating.id };
    }

    // ── EP-69: Edit an existing rating ────────────────────────────────────────

    async editRating(userId: string, orderId: string, dto: CreateRatingDto) {
        const incomingVendorId = dto.vendor_profile_id;
        const existing = await this.prisma.vendorRating.findUnique({
            where: {
                order_id: orderId,
            },
        });
        if (!existing) {
            throw new NotFoundException({ code: 'RATING_NOT_FOUND', message: 'No rating found for this order.' });
        }
        if (existing.user_id !== userId) {
            throw new ForbiddenException({ code: 'ACCESS_DENIED', message: 'Cannot edit this rating.' });
        }

        if (incomingVendorId && existing.vendor_id !== incomingVendorId) {
            throw new BadRequestException({
                code: 'VENDOR_MISMATCH',
                message: 'vendor_profile_id does not match the existing rating vendor.',
            });
        }

        await this.prisma.vendorRating.update({
            where: { id: existing.id },
            data: {
                rating: dto.rating,
                review: dto.review ?? null,
            },
        });

        await this.recomputeVendorRating(existing.vendor_id);
        await this.redis.del(`ratings:user:${userId}`);

        return { success: true };
    }

    // ── EP-70: List all ratings by the authenticated user ─────────────────────

    async listMyRatings(userId: string) {
        const cacheKey = `ratings:user:${userId}`;

        const cached = await this.redis.get(cacheKey);
        if (cached) {
            this.logger.log(`Cache hit for user ratings: ${userId}`);
            return JSON.parse(cached);
        }

        const ratings = await this.prisma.vendorRating.findMany({
            where: { user_id: userId },
            orderBy: { created_at: 'desc' },
            select: {
                id: true,
                order_id: true,
                rating: true,
                review: true,
                created_at: true,
                vendor: {
                    select: {
                        business_name: true,
                    },
                },
            },
        });

        const result = ratings.map((r) => ({
            rating_id: r.id,
            order_id: r.order_id,
            vendor_name: r.vendor.business_name,
            rating: r.rating,
            review: r.review,
            created_at: r.created_at,
        }));

        await this.redis.set(cacheKey, JSON.stringify(result), RATINGS_CACHE_TTL);

        return result;
    }

    /** Invalidate user ratings cache and refresh vendor aggregates (e.g. after EP-114 rate). */
    async refreshCachesAfterRating(userId: string, vendorId: string) {
        await this.recomputeVendorRating(vendorId);
        await this.redis.del(`ratings:user:${userId}`);
    }

    // ── EP-71: Vendor's own rating summary ────────────────────────────────────

    async getVendorSummary(vendorUserId: string) {
        const vendorProfile = await this.prisma.vendorProfile.findUnique({
            where: { user_id: vendorUserId },
            select: { id: true, avg_rating: true, rating_count: true },
        });
        if (!vendorProfile) {
            throw new NotFoundException({ code: 'VENDOR_PROFILE_NOT_FOUND', message: 'Vendor profile not found.' });
        }

        const cacheKey = `ratings:vendor:summary:${vendorProfile.id}`;
        const cached = await this.redis.get(cacheKey);
        if (cached) {
            this.logger.log(`Cache hit for vendor summary: ${vendorProfile.id}`);
            return JSON.parse(cached);
        }

        // Build breakdown { "5": count, "4": count, ... }
        const grouped = await this.prisma.vendorRating.groupBy({
            by: ['rating'],
            where: { vendor_id: vendorProfile.id, is_hidden: false },
            _count: { rating: true },
        });

        const breakdown: Record<string, number> = { '5': 0, '4': 0, '3': 0, '2': 0, '1': 0 };
        for (const g of grouped) {
            breakdown[String(g.rating)] = g._count.rating;
        }

        const result = {
            avg_rating: Number(vendorProfile.avg_rating),
            total_ratings: vendorProfile.rating_count,
            breakdown,
        };

        await this.redis.set(cacheKey, JSON.stringify(result), RATINGS_CACHE_TTL);

        return result;
    }

    // ── EP-71b: Paginated vendor reviews ──────────────────────────────────────

    async getVendorReviews(vendorUserId: string, query: VendorReviewsQueryDto) {
        const vendorProfile = await this.prisma.vendorProfile.findUnique({
            where: { user_id: vendorUserId },
            select: { id: true },
        });
        if (!vendorProfile) {
            throw new NotFoundException({ code: 'VENDOR_PROFILE_NOT_FOUND', message: 'Vendor profile not found.' });
        }

        const page = query.page ?? 1;
        const skip = (page - 1) * REVIEWS_PAGE_SIZE;

        const where: Record<string, unknown> = {
            vendor_id: vendorProfile.id,
            is_hidden: false,
        };
        if (query.filter_rating) {
            where.rating = query.filter_rating;
        }

        const reviews = await this.prisma.vendorRating.findMany({
            where,
            orderBy: { created_at: 'desc' },
            skip,
            take: REVIEWS_PAGE_SIZE,
            select: {
                id: true,
                rating: true,
                review: true,
                created_at: true,
                user: {
                    select: {
                        full_name: true,
                    },
                },
            },
        });

        return reviews.map((r) => ({
            rating_id: r.id,
            rating: r.rating,
            review: r.review,
            user_name: this.maskName(r.user.full_name),
            created_at: r.created_at,
        }));
    }

    // ── Private helpers ───────────────────────────────────────────────────────

    /**
     * Recompute avg_rating and rating_count on VendorProfile.
     * Called inline after every rating create/update.
     */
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

        // Invalidate related caches
        await this.redis.del(
            `ratings:vendor:summary:${vendorId}`,
        );

        this.logger.log(`Recomputed rating for vendor ${vendorId}: avg=${agg._avg.rating}, count=${agg._count.rating}`);
    }

    /** Mask user name for privacy: "Riya Kumar" → "Riya K." */
    private maskName(fullName: string): string {
        const parts = fullName.trim().split(/\s+/);
        if (parts.length <= 1) return fullName;
        return `${parts[0]} ${parts[parts.length - 1][0]}.`;
    }
}
