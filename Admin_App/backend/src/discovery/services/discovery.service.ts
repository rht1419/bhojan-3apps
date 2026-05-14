import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  FoodType,
  PromotionEventType,
  PromotionTargetType,
  Role,
  SubsidyType,
} from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';
import { getActiveSlotCategoryIds } from '../../menu/services/vendor-hours.service.js';

function utcToIst(timeUtc: string): string {
  const [h, m] = timeUtc.split(':').map(Number);
  const totalMinutesIst = (h * 60 + m + 330) % 1440;
  const istH = Math.floor(totalMinutesIst / 60);
  const istM = totalMinutesIst % 60;
  return `${String(istH).padStart(2, '0')}:${String(istM).padStart(2, '0')}`;
}

type VendorFilters = {
  food_type?: FoodType;
  is_open?: boolean;
  sort_by?: 'rating' | 'display_order';
  page?: number;
};

@Injectable()
export class DiscoveryService {
  constructor(
    private prisma: PrismaService,
    private redis: RedisService,
  ) {}

  private dec(value: unknown): number | null {
    if (value === null || value === undefined) return null;
    return Number(value);
  }

  /** Aligns with getMenu: no rows → null; otherwise delegates to getActiveSlotCategoryIds. */
  private computeActiveSlotCategoryIdsFromSlots(
    slots:
      | Array<{
          days_of_week: number[];
          start_time: string;
          end_time: string;
          slot_categories: { category_id: string }[];
        }>
      | undefined
      | null,
  ): Set<string> | null {
    if (!slots?.length) return null;
    return getActiveSlotCategoryIds(
      slots.map((s) => ({
        days_of_week: s.days_of_week,
        start_time: s.start_time,
        end_time: s.end_time,
        slot_categories: s.slot_categories.map((sc) => ({ category_id: sc.category_id })),
      })),
    );
  }

  /** Slots configured for today but current time in a gap → closed for discovery UX. */
  private effectiveIsOpenGivenSlots(dbIsOpen: boolean, activeSlotCategoryIds: Set<string> | null): boolean {
    if (activeSlotCategoryIds !== null && activeSlotCategoryIds.size === 0) return false;
    return dbIsOpen;
  }

  private async getTenantSettings(tenantId: string) {
    const settings = await this.prisma.tenantSettings.findUnique({
      where: { tenant_id: tenantId },
      select: {
        subsidy_per_meal: true,
        subsidy_type: true,
        is_discovery_enabled: true,
      },
    });
    return {
      subsidyAmount: this.dec(settings?.subsidy_per_meal) ?? 0,
      subsidyType: settings?.subsidy_type ?? SubsidyType.FLAT,
      discoveryEnabled: settings?.is_discovery_enabled ?? true,
    };
  }

  private mapVendorRow(
    mapping: {
      is_featured: boolean;
      display_order: number;
      vendor: {
        id: string;
        business_name: string;
        cuisine: string | null;
        logo_url: string | null;
        banner_url: string | null;
        is_open: boolean;
        avg_rating: unknown;
        rating_count: number;
        accepts_orders: boolean;
      };
    },
    subsidyAmount: number,
    subsidyType: SubsidyType,
    foodTypes: FoodType[] = [],
  ) {
    return {
      vendor_profile_id: mapping.vendor.id,
      business_name: mapping.vendor.business_name,
      cuisine: mapping.vendor.cuisine,
      logo_url: mapping.vendor.logo_url,
      banner_url: mapping.vendor.banner_url,
      is_open: mapping.vendor.is_open,
      avg_rating: this.dec(mapping.vendor.avg_rating),
      rating_count: mapping.vendor.rating_count,
      is_featured: mapping.is_featured,
      display_order: mapping.display_order,
      subsidy_per_meal: subsidyAmount,
      subsidy_type: subsidyType,
      accepts_orders: mapping.vendor.accepts_orders,
      food_types: foodTypes,
    };
  }

  async getDefaultTenant(userId: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { default_tenant_id: true },
    });
    return { default_tenant_id: user?.default_tenant_id ?? null };
  }

  async getVendors(tenantId: string, siteId: string, filters: VendorFilters) {
    const [tenant, site] = await Promise.all([
      this.prisma.tenant.findFirst({
        where: { id: tenantId, is_active: true },
        select: { id: true },
      }),
      this.prisma.tenantSite.findFirst({
        where: { id: siteId, tenant_id: tenantId, is_active: true },
        select: { id: true },
      }),
    ]);
    if (!tenant)
      throw new NotFoundException({
        code: 'TENANT_NOT_FOUND',
        message: 'Tenant not found.',
      });
    if (!site)
      throw new NotFoundException({
        code: 'SITE_NOT_FOUND',
        message: 'Site not found.',
      });

    const settings = await this.getTenantSettings(tenantId);
    if (!settings.discoveryEnabled) {
      return { data: [], total: 0, page: filters.page ?? 1 };
    }

    const cacheKey = `site_vendors:${tenantId}:${siteId}`;
    const cached = await this.redis.get(cacheKey);
    if (
      cached &&
      !filters.food_type &&
      filters.is_open === undefined &&
      !filters.sort_by
    ) {
      return JSON.parse(cached) as Record<string, unknown>;
    }

    const mappings = await this.prisma.tenantVendorMapping.findMany({
      where: {
        tenant_id: tenantId,
        site_id: siteId,
        is_visible: true,
        ...(filters.is_open !== undefined && {
          vendor: { is_open: filters.is_open },
        }),
      },
      select: {
        is_featured: true,
        display_order: true,
        vendor: {
          select: {
            id: true,
            business_name: true,
            cuisine: true,
            logo_url: true,
            banner_url: true,
            is_open: true,
            avg_rating: true,
            rating_count: true,
            accepts_orders: true,
            schedule_slots: {
              select: {
                days_of_week: true,
                start_time: true,
                end_time: true,
                slot_categories: { select: { category_id: true } },
              },
            },
            menu_items: filters.food_type
              ? {
                  where: {
                    is_active: true,
                    food_type: filters.food_type,
                  },
                  select: { id: true },
                  take: 1,
                }
              : false,
          },
        },
      },
      orderBy: [{ is_featured: 'desc' }, { display_order: 'asc' }],
    });

    const filtered = mappings.filter((m) => {
      if (!filters.food_type) return true;
      return (
        Array.isArray(m.vendor.menu_items) && m.vendor.menu_items.length > 0
      );
    });

    // Batch-check holidays for today across all fetched vendors
    const todayIstBatch = new Date(Date.now() + 5.5 * 60 * 60 * 1000);
    const todayMidnightBatch = new Date(
      Date.UTC(todayIstBatch.getUTCFullYear(), todayIstBatch.getUTCMonth(), todayIstBatch.getUTCDate()),
    );
    const vendorIds = filtered.map((m) => m.vendor.id);
    const holidaysToday = await this.prisma.vendorHoliday.findMany({
      where: { vendor_id: { in: vendorIds }, date: todayMidnightBatch },
      select: { vendor_id: true },
    });
    const holidayVendorIds = new Set(holidaysToday.map((h) => h.vendor_id));

    // Compute distinct food types per vendor from active menu items so the UI
    // can show accurate VEG / NON-VEG / VEGAN / JAIN badges instead of a
    // hard-coded VEG label.
    const foodTypeRows =
      vendorIds.length === 0
        ? []
        : await this.prisma.menuItem.groupBy({
            by: ['vendor_id', 'food_type'],
            where: { vendor_id: { in: vendorIds }, is_active: true },
          });
    const foodTypesByVendor = new Map<string, FoodType[]>();
    for (const row of foodTypeRows) {
      const list = foodTypesByVendor.get(row.vendor_id) ?? [];
      list.push(row.food_type);
      foodTypesByVendor.set(row.vendor_id, list);
    }

    const data = filtered
      .map((m) => {
        const row = this.mapVendorRow(
          m,
          settings.subsidyAmount,
          settings.subsidyType,
          foodTypesByVendor.get(m.vendor.id) ?? [],
        );
        const activeSlotCategoryIds = this.computeActiveSlotCategoryIdsFromSlots(m.vendor.schedule_slots);
        return {
          ...row,
          is_open: holidayVendorIds.has(m.vendor.id)
            ? false
            : this.effectiveIsOpenGivenSlots(m.vendor.is_open, activeSlotCategoryIds),
        };
      })
      .sort((a, b) => {
        if (a.is_open !== b.is_open) return a.is_open ? -1 : 1;
        if (filters.sort_by === 'rating')
          return (b.avg_rating ?? 0) - (a.avg_rating ?? 0);
        if (a.is_featured !== b.is_featured) return a.is_featured ? -1 : 1;
        return a.display_order - b.display_order;
      });

    const response = { data, total: data.length, page: filters.page ?? 1 };
    if (
      !filters.food_type &&
      filters.is_open === undefined &&
      !filters.sort_by
    ) {
      await this.redis.set(
        cacheKey,
        JSON.stringify(response),
        Number(process.env.REDIS_VENDOR_LIST_TTL ?? 120),
      );
    }
    return response;
  }

  async getSiteVendors(
    tenantId: string,
    siteId: string,
    role: Role,
    filters: VendorFilters,
  ) {
    const site = await this.prisma.tenantSite.findFirst({
      where: { id: siteId, tenant_id: tenantId, is_active: true },
      select: { id: true, name: true, city: true },
    });
    if (!site)
      throw new NotFoundException({
        code: 'SITE_NOT_FOUND',
        message: 'Site not found.',
      });

    const result = await this.getVendors(tenantId, siteId, filters);
    const vendors = (result.data as Array<Record<string, unknown>>).map((v) => {
      if (role === Role.GUEST) {
        return {
          ...v,
          subsidy_badge: { applicable: false, amount: 0, label: null },
        };
      }

      const amount = Number(v.subsidy_per_meal ?? 0);
      return {
        ...v,
        subsidy_badge: {
          applicable: amount > 0,
          amount,
          label: amount > 0 ? `₹${amount} subsidy` : null,
        },
      };
    });

    return { site, vendors };
  }

  async getMenu(vendorId: string, tenantId: string) {
    const cacheKey = `menu:${vendorId}:${tenantId}`;

    // Check holiday BEFORE cache so a holiday day always returns is_open:false
    const todayIst = new Date(Date.now() + 5.5 * 60 * 60 * 1000);
    const todayUtcMidnight = new Date(
      Date.UTC(todayIst.getUTCFullYear(), todayIst.getUTCMonth(), todayIst.getUTCDate()),
    );
    const todayHoliday = await this.prisma.vendorHoliday.findUnique({
      where: { vendor_id_date: { vendor_id: vendorId, date: todayUtcMidnight } },
      select: { id: true, reason: true },
    });

    const cached = await this.redis.get(cacheKey);
    if (cached && !todayHoliday) return JSON.parse(cached) as unknown;

    const vendorProfile = await this.prisma.vendorProfile.findUnique({
      where: { id: vendorId },
      select: {
        is_open: true,
        accepts_orders: true,
        cuisine: true,
        avg_rating: true,
        rating_count: true,
        logo_url: true,
        banner_url: true,
        schedules: {
          where: { day_of_week: new Date().getUTCDay() },
          select: { close_time: true },
        },
        schedule_slots: {
          select: {
            days_of_week: true,
            start_time: true,
            end_time: true,
            slot_categories: { select: { category_id: true } },
          },
        },
      },
    });

    const categories = await this.prisma.menuCategory.findMany({
      where: { vendor_id: vendorId, is_active: true },
      select: {
        id: true,
        name: true,
        display_order: true,
        items: {
          where: { is_active: true },
          select: {
            id: true,
            name: true,
            description: true,
            base_price: true,
            food_type: true,
            image_url: true,
            is_available: true,
            attributes: true,
            variants: {
              where: { is_active: true },
              select: { id: true, name: true, price_delta: true },
            },
            addons: {
              where: { is_active: true },
              select: { id: true, name: true, price: true, is_required: true },
            },
          },
          orderBy: { display_order: 'asc' },
        },
      },
      orderBy: { display_order: 'asc' },
    });

    const constraints = await this.prisma.menuConstraint.findMany({
      where: { tenant_id: tenantId, vendor_id: vendorId },
      select: {
        item_id: true,
        is_visible: true,
        force_oos: true,
        max_qty_per_item: true,
      },
    });
    const constraintMap = new Map(constraints.map((c) => [c.item_id, c]));

    const todayCloseUtc = vendorProfile?.schedules?.[0]?.close_time ?? null;
    const closing_time = todayCloseUtc ? utcToIst(todayCloseUtc) : null;

    const activeSlotCategoryIds = this.computeActiveSlotCategoryIdsFromSlots(vendorProfile?.schedule_slots);

    const categories_data = categories
      .filter((cat) => activeSlotCategoryIds === null || activeSlotCategoryIds.has(cat.id))
      .map((cat) => ({
      category_name: cat.name,
      display_order: cat.display_order,
      items: cat.items
        .map((item) => {
          const c = constraintMap.get(item.id);
          if (c && !c.is_visible) return null;
          return {
            ...item,
            base_price: this.dec(item.base_price),
            is_available: c?.force_oos ? false : item.is_available,
            variants: item.variants.map((v) => ({
              ...v,
              price_delta: this.dec(v.price_delta),
            })),
            addons: item.addons.map((a) => ({
              ...a,
              price: this.dec(a.price),
            })),
            max_qty_per_item: c?.max_qty_per_item ?? null,
          };
        })
        .filter(Boolean),
    }));

    const data = {
      is_open: todayHoliday ? false : this.effectiveIsOpenGivenSlots(vendorProfile?.is_open ?? false, activeSlotCategoryIds),
      holiday_reason: todayHoliday?.reason ?? null,
      accepts_orders: vendorProfile?.accepts_orders ?? true,
      closing_time,
      cuisine: vendorProfile?.cuisine ?? null,
      avg_rating: vendorProfile?.avg_rating ? Number(vendorProfile.avg_rating) : 0,
      rating_count: vendorProfile?.rating_count ?? 0,
      logo_url: vendorProfile?.logo_url ?? null,
      banner_url: vendorProfile?.banner_url ?? null,
      categories: categories_data,
    };

    await this.redis.set(
      cacheKey,
      JSON.stringify(data),
      Number(process.env.REDIS_MENU_TTL ?? 300),
    );
    return data;
  }

  async getItem(itemId: string) {
    const item = await this.prisma.menuItem.findFirst({
      where: { id: itemId, is_active: true },
      select: {
        id: true,
        name: true,
        description: true,
        base_price: true,
        food_type: true,
        image_url: true,
        is_available: true,
        attributes: true,
        variants: {
          where: { is_active: true },
          select: { id: true, name: true, price_delta: true },
        },
        addons: {
          where: { is_active: true },
          select: { id: true, name: true, price: true, is_required: true },
        },
      },
    });
    if (!item)
      throw new NotFoundException({
        code: 'MENU_ITEM_NOT_FOUND',
        message: 'Menu item not found.',
      });

    return {
      ...item,
      base_price: this.dec(item.base_price),
      variants: item.variants.map((v) => ({
        ...v,
        price_delta: this.dec(v.price_delta),
      })),
      addons: item.addons.map((a) => ({ ...a, price: this.dec(a.price) })),
    };
  }

  async search(
    tenantId: string,
    query: string,
    opts: {
      site_id?: string;
      category_id?: string;
      min_rating?: number;
      veg_only?: boolean;
      is_open?: boolean;
      sort_by?: 'price_asc' | 'price_desc' | 'low_calorie' | 'high_protein';
      page?: number;
    },
  ) {
    if (!query?.trim())
      throw new BadRequestException({
        code: 'VALIDATION_ERROR',
        message: 'q is required.',
      });
    const q = query.trim();
    const cacheKey = `search:v2:${tenantId}:${opts.site_id ?? 'all'}:${q.toLowerCase()}`;
    const cached = await this.redis.get(cacheKey);
    if (
      cached &&
      !opts.category_id &&
      !opts.min_rating &&
      !opts.veg_only &&
      opts.is_open === undefined &&
      !opts.sort_by
    ) {
      return JSON.parse(cached) as unknown;
    }

    const mapWhere = {
      tenant_id: tenantId,
      is_visible: true,
      ...(opts.site_id && { site_id: opts.site_id }),
      ...(opts.is_open !== undefined && { vendor: { is_open: opts.is_open } }),
      ...(opts.min_rating !== undefined && {
        vendor: { avg_rating: { gte: opts.min_rating } },
      }),
    };

    const vendorMappings = await this.prisma.tenantVendorMapping.findMany({
      where: mapWhere,
      select: {
        vendor: {
          select: {
            id: true,
            business_name: true,
            cuisine: true,
            logo_url: true,
            banner_url: true,
            avg_rating: true,
            is_open: true,
          },
        },
      },
      take: 100,
    });

    const vendorMatchRows = vendorMappings
      .map((m) => m.vendor)
      .filter((v) => v.business_name.toLowerCase().includes(q.toLowerCase()));
    const vendorsById = new Map<string, (typeof vendorMatchRows)[number]>();
    for (const v of vendorMatchRows) {
      if (!vendorsById.has(v.id)) vendorsById.set(v.id, v);
    }
    const vendors = Array.from(vendorsById.values()).map((v) => ({
      id: v.id,
      business_name: v.business_name,
      cuisine: v.cuisine,
      logo_url: v.logo_url,
      banner_url: v.banner_url,
      avg_rating: this.dec(v.avg_rating),
      is_open: v.is_open,
    }));

    const items = await this.prisma.menuItem.findMany({
      where: {
        is_active: true,
        name: { contains: q, mode: 'insensitive' },
        ...(opts.veg_only && { food_type: FoodType.VEG }),
        ...(opts.category_id && { category_id: opts.category_id }),
        vendor_profile: {
          tenant_mappings: {
            some: {
              tenant_id: tenantId,
              is_visible: true,
              ...(opts.site_id && { site_id: opts.site_id }),
            },
          },
        },
      },
      select: {
        id: true,
        name: true,
        base_price: true,
        food_type: true,
        image_url: true,
        attributes: true,
        vendor_profile: { select: { id: true, business_name: true } },
      },
      take: 50,
    });

    const normalizedItems = items.map((i) => ({
      id: i.id,
      name: i.name,
      base_price: this.dec(i.base_price),
      vendor_profile_id: i.vendor_profile.id,
      vendor_name: i.vendor_profile.business_name,
      food_type: i.food_type,
      image_url: i.image_url,
      attributes: i.attributes,
    }));

    if (opts.sort_by) {
      normalizedItems.sort((a, b) => {
        const caloriesA = Number(
          (a.attributes as Record<string, unknown> | null)?.calories_kcal ?? 0,
        );
        const caloriesB = Number(
          (b.attributes as Record<string, unknown> | null)?.calories_kcal ?? 0,
        );
        const proteinA = Number(
          (a.attributes as Record<string, unknown> | null)?.protein_g ?? 0,
        );
        const proteinB = Number(
          (b.attributes as Record<string, unknown> | null)?.protein_g ?? 0,
        );

        if (opts.sort_by === 'price_asc')
          return (a.base_price ?? 0) - (b.base_price ?? 0);
        if (opts.sort_by === 'price_desc')
          return (b.base_price ?? 0) - (a.base_price ?? 0);
        if (opts.sort_by === 'low_calorie') return caloriesA - caloriesB;
        if (opts.sort_by === 'high_protein') return proteinB - proteinA;
        return 0;
      });
    }

    const response = {
      vendors,
      items: normalizedItems,
      total_vendors: vendors.length,
      total_items: normalizedItems.length,
    };

    if (
      !opts.category_id &&
      !opts.min_rating &&
      !opts.veg_only &&
      opts.is_open === undefined &&
      !opts.sort_by
    ) {
      await this.redis.set(
        cacheKey,
        JSON.stringify(response),
        Number(process.env.REDIS_SEARCH_TTL ?? 60),
      );
    }
    return response;
  }

  async getRecentVendors(userId: string, tenantId: string, limit = 5) {
    const recent = await this.prisma.vendorRating.findMany({
      where: {
        user_id: userId,
        vendor: {
          tenant_mappings: {
            some: { tenant_id: tenantId, is_visible: true },
          },
        },
      },
      select: {
        vendor_id: true,
        created_at: true,
        vendor: {
          select: { business_name: true, logo_url: true, is_open: true },
        },
      },
      orderBy: { created_at: 'desc' },
      take: 100,
    });

    const dedup = new Map<string, (typeof recent)[number]>();
    for (const row of recent) {
      if (!dedup.has(row.vendor_id)) dedup.set(row.vendor_id, row);
      if (dedup.size >= limit) break;
    }

    return Array.from(dedup.values()).map((row) => ({
      vendor_profile_id: row.vendor_id,
      business_name: row.vendor.business_name,
      logo_url: row.vendor.logo_url,
      last_ordered_at: row.created_at,
      is_open: row.vendor.is_open,
    }));
  }

  async getPromotions(tenantId: string, siteId?: string) {
    const cacheKey = `discovery_promotions:${tenantId}:${siteId ?? 'all'}`;
    const cached = await this.redis.get(cacheKey);
    if (cached) return JSON.parse(cached) as unknown;

    const rows = await this.prisma.promotion.findMany({
      where: {
        tenant_id: tenantId,
        ...(siteId ? { OR: [{ site_id: siteId }, { site_id: null }] } : {}),
        is_active: true,
        start_at: { lte: new Date() },
        end_at: { gte: new Date() },
      },
      select: {
        id: true,
        title: true,
        image_url: true,
        cta_text: true,
        target_type: true,
        target_id: true,
      },
      orderBy: { display_order: 'asc' },
    });

    const enriched = await Promise.all(
      rows.map(async (p) => {
        let vendorId: string | null = null;
        let vendorName: string | null = null;

        if (p.target_type === PromotionTargetType.VENDOR && p.target_id) {
          const v = await this.prisma.vendorProfile.findUnique({
            where: { id: p.target_id },
            select: { id: true, business_name: true },
          });
          vendorId = v?.id ?? null;
          vendorName = v?.business_name ?? null;
        } else if (p.target_type === PromotionTargetType.MENU_ITEM && p.target_id) {
          const item = await this.prisma.menuItem.findUnique({
            where: { id: p.target_id },
            select: { vendor_id: true, vendor_profile: { select: { business_name: true } } },
          });
          vendorId = item?.vendor_id ?? null;
          vendorName = item?.vendor_profile?.business_name ?? null;
        } else if (p.target_type === PromotionTargetType.MENU_CATEGORY && p.target_id) {
          const category = await this.prisma.menuCategory.findUnique({
            where: { id: p.target_id },
            select: { vendor_id: true, vendor_profile: { select: { business_name: true } } },
          });
          vendorId = category?.vendor_id ?? null;
          vendorName = category?.vendor_profile?.business_name ?? null;
        }

        return {
          ...p,
          vendor_id: vendorId,
          vendor_name: vendorName,
        };
      }),
    );

    await this.redis.set(cacheKey, JSON.stringify(enriched), 60);
    return enriched;
  }

  async trackPromotionClick(promotionId: string, userId: string) {
    const promotion = await this.prisma.promotion.findUnique({
      where: { id: promotionId },
      select: { id: true },
    });
    if (!promotion)
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Promotion not found.',
      });

    await this.prisma.promotionEvent.create({
      data: {
        promotion_id: promotionId,
        user_id: userId,
        event_type: PromotionEventType.CLICK,
      },
    });
    return { success: true };
  }

  async trackPromotionImpression(promotionId: string, userId: string) {
    const promotion = await this.prisma.promotion.findUnique({
      where: { id: promotionId },
      select: { id: true },
    });
    if (!promotion)
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Promotion not found.',
      });

    await this.prisma.promotionEvent.create({
      data: {
        promotion_id: promotionId,
        user_id: userId,
        event_type: PromotionEventType.IMPRESSION,
      },
    });
    return { success: true };
  }

  async getVendorPromotions(userId: string) {
    const vendor = await this.prisma.vendorProfile.findUnique({
      where: { user_id: userId },
      select: { id: true },
    });
    if (!vendor)
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Vendor profile not found.',
      });

    const mappings = await this.prisma.tenantVendorMapping.findMany({
      where: { vendor_id: vendor.id },
      select: { tenant_id: true },
    });
    const tenantIds = [...new Set(mappings.map((m) => m.tenant_id))];

    // Align with customer discovery `getPromotions(tenantId)`: users see all active banners for
    // their tenant (including tenant-wide / null-target promos and promos for other vendors).
    // The old OR(target vendor | items | categories) hid everything except strictly
    // "about this vendor", so mapped vendors often saw zero while guests saw many.
    if (tenantIds.length === 0) {
      return {
        live: [],
        upcoming: [],
        past: [],
        counts: { live: 0, upcoming: 0, past: 0, total: 0 },
      };
    }

    const tenantFilter = { tenant_id: { in: tenantIds } };
    const now = new Date();
    const pastCutoff = new Date(now);
    pastCutoff.setDate(pastCutoff.getDate() - 90);

    const eventInclude = {
      events: {
        select: { event_type: true },
      },
    } as const;

    const [live, upcoming, past] = await Promise.all([
      this.prisma.promotion.findMany({
        where: {
          ...tenantFilter,
          is_active: true,
          start_at: { lte: now },
          end_at: { gte: now },
        },
        include: eventInclude,
        orderBy: [{ display_order: 'asc' }, { created_at: 'desc' }],
      }),
      this.prisma.promotion.findMany({
        where: {
          ...tenantFilter,
          start_at: { gt: now },
        },
        include: eventInclude,
        orderBy: [{ start_at: 'asc' }, { display_order: 'asc' }],
      }),
      this.prisma.promotion.findMany({
        where: {
          ...tenantFilter,
          end_at: { lt: now, gte: pastCutoff },
        },
        include: eventInclude,
        orderBy: [{ end_at: 'desc' }],
        take: 50,
      }),
    ]);

    const mapRow = (
      p: (typeof live)[number],
      phase: 'live' | 'upcoming' | 'past',
    ) => {
      const clicks = p.events.filter((e) => e.event_type === PromotionEventType.CLICK).length;
      const impressions = p.events.filter(
        (e) => e.event_type === PromotionEventType.IMPRESSION,
      ).length;

      let status: string;
      if (phase === 'past') {
        status = 'ENDED';
      } else if (phase === 'upcoming') {
        status = p.is_active ? 'SCHEDULED' : 'PAUSED';
      } else {
        status = p.is_active ? 'ACTIVE' : 'INACTIVE';
      }

      return {
        id: p.id,
        title: p.title,
        image_url: p.image_url,
        cta_text: p.cta_text,
        target_type: p.target_type,
        target_id: p.target_id,
        // Alias for target_type (older mobile builds)
        type: p.target_type,
        start_date: p.start_at,
        end_date: p.end_at,
        start_at: p.start_at,
        end_at: p.end_at,
        display_order: p.display_order,
        is_active: p.is_active,
        impressions,
        clicks,
        status,
        phase,
      };
    };

    return {
      live: live.map((p) => mapRow(p, 'live')),
      upcoming: upcoming.map((p) => mapRow(p, 'upcoming')),
      past: past.map((p) => mapRow(p, 'past')),
      counts: {
        live: live.length,
        upcoming: upcoming.length,
        past: past.length,
        total: live.length + upcoming.length + past.length,
      },
    };
  }
}
