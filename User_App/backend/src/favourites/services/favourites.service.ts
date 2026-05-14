import {
    Injectable,
    Logger,
    ConflictException,
    BadRequestException,
    NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';
import { CreateFavouriteDto } from '../dto/create-favourite.dto.js';

const FAVOURITES_CACHE_TTL = 300; // 5 minutes

@Injectable()
export class FavouritesService {
    private readonly logger = new Logger(FavouritesService.name);

    constructor(
        private prisma: PrismaService,
        private redis: RedisService,
    ) { }

    // ── EP-58: List favourite vendors ─────────────────────────────────────────

    async listFavouriteVendors(userId: string) {
        const cacheKey = `favourites:${userId}`;

        // Try cache first
        const cached = await this.redis.get(cacheKey);
        if (cached) {
            this.logger.log(`Cache hit for favourites: ${userId}`);
            return JSON.parse(cached);
        }

        const favourites = await this.prisma.userFavourite.findMany({
            where: { user_id: userId },
            orderBy: { created_at: 'desc' },
            select: {
                created_at: true,
                vendor: {
                    select: {
                        id: true,
                        business_name: true,
                        logo_url: true,
                        banner_url: true,
                        cuisine: true,
                        avg_rating: true,
                        rating_count: true,
                        is_open: true,
                        accepts_orders: true,
                    },
                },
            },
        });

        // Distinct food types per vendor so the Saved card can render accurate
        // VEG / NON-VEG / VEGAN / JAIN badges.
        const vendorIds = favourites.map((f) => f.vendor.id);
        const foodTypeRows =
            vendorIds.length === 0
                ? []
                : await this.prisma.menuItem.groupBy({
                      by: ['vendor_id', 'food_type'],
                      where: { vendor_id: { in: vendorIds }, is_active: true },
                  });
        const foodTypesByVendor = new Map<string, string[]>();
        for (const row of foodTypeRows) {
            const list = foodTypesByVendor.get(row.vendor_id) ?? [];
            list.push(row.food_type);
            foodTypesByVendor.set(row.vendor_id, list);
        }

        const result = favourites.map((f) => ({
            vendor_profile_id: f.vendor.id,
            business_name: f.vendor.business_name,
            logo_url: f.vendor.logo_url,
            banner_url: f.vendor.banner_url,
            cuisine: f.vendor.cuisine,
            avg_rating: Number(f.vendor.avg_rating), // Decimal → number
            rating_count: f.vendor.rating_count,
            is_open: f.vendor.is_open,
            accepts_orders: f.vendor.accepts_orders,
            food_types: foodTypesByVendor.get(f.vendor.id) ?? [],
            is_favourited: true,
            favourited_at: f.created_at,
        }));

        // Store in cache
        await this.redis.set(cacheKey, JSON.stringify(result), FAVOURITES_CACHE_TTL);

        return result;
    }

    // ── EP-59: Add vendor to favourites ───────────────────────────────────────

    async addFavourite(userId: string, dto: CreateFavouriteDto) {
        const vendorProfileId = dto.vendor_profile_id;
        if (!vendorProfileId) {
            throw new BadRequestException({
                code: 'VALIDATION_ERROR',
                message: 'vendor_profile_id is required.',
            });
        }

        // Check vendor exists
        const vendor = await this.prisma.vendorProfile.findUnique({
            where: { id: vendorProfileId },
            select: { id: true },
        });
        if (!vendor) {
            throw new NotFoundException({ code: 'VENDOR_NOT_FOUND', message: 'Vendor not found.' });
        }

        // Check not already favourited
        const existing = await this.prisma.userFavourite.findUnique({
            where: {
                user_id_vendor_id: {
                    user_id: userId,
                    vendor_id: vendorProfileId,
                },
            },
        });
        if (existing) {
            throw new ConflictException({ code: 'ALREADY_FAVOURITED', message: 'Vendor is already in your favourites.' });
        }

        await this.prisma.userFavourite.create({
            data: {
                user_id: userId,
                vendor_id: vendorProfileId,
            },
        });

        // Invalidate cache so next GET is fresh
        await this.redis.del(`favourites:${userId}`);

        return { success: true };
    }

    // ── EP-60: Remove vendor from favourites ──────────────────────────────────

    async removeFavourite(userId: string, vendorId: string) {
        const existing = await this.prisma.userFavourite.findUnique({
            where: {
                user_id_vendor_id: {
                    user_id: userId,
                    vendor_id: vendorId,
                },
            },
        });
        // Idempotent: duplicate DELETEs (double tap / retry) must not 404.
        if (existing) {
            await this.prisma.userFavourite.delete({
                where: {
                    user_id_vendor_id: {
                        user_id: userId,
                        vendor_id: vendorId,
                    },
                },
            });
        }

        await this.redis.del(`favourites:${userId}`);

        return { success: true };
    }
}