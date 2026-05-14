import {
  BadRequestException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import {
  AuditAction,
  AuditModule,
  PromotionEventType,
  PromotionTargetType,
} from '@prisma/client';
import { AuditService } from '../../audit/services/audit.service.js';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';

@Injectable()
export class AdminDiscoveryService {
  private readonly logger = new Logger(AdminDiscoveryService.name);

  constructor(
    private prisma: PrismaService,
    private redis: RedisService,
    private audit: AuditService,
  ) {}

  private dec(value: unknown): number {
    return Number(value ?? 0);
  }

  private async invalidatePromotionCache(tenantId: string) {
    await this.redis.del(`discovery_promotions:${tenantId}`);
  }

  async listPromotions(tenantId: string, isActive?: boolean) {
    const rows = await this.prisma.promotion.findMany({
      where: {
        tenant_id: tenantId,
        ...(isActive !== undefined && { is_active: isActive }),
      },
      select: {
        id: true,
        tenant_id: true,
        title: true,
        image_url: true,
        cta_text: true,
        target_type: true,
        target_id: true,
        start_at: true,
        end_at: true,
        is_active: true,
        display_order: true,
        _count: { select: { events: true } },
      },
      orderBy: [{ display_order: 'asc' }, { created_at: 'desc' }],
    });

    return rows.map((r) => ({
      ...r,
      event_count: r._count.events,
    }));
  }

  async createPromotion(
    dto: {
      tenant_id: string;
      title: string;
      image_url: string;
      cta_text?: string;
      target_type: PromotionTargetType;
      target_id?: string;
      start_at: string;
      end_at: string;
      display_order?: number;
    },
    adminId: string,
  ) {
    const startAt = new Date(dto.start_at);
    const endAt = new Date(dto.end_at);
    if (!(startAt < endAt)) {
      throw new BadRequestException({
        code: 'VALIDATION_ERROR',
        message: 'start_at must be less than end_at.',
      });
    }

    // Validate Target ID mapping to Tenant
    if (dto.target_id) {
      let vendorId: string | null = null;

      if (dto.target_type === PromotionTargetType.VENDOR) {
        vendorId = dto.target_id;
      } else if (dto.target_type === PromotionTargetType.MENU_ITEM) {
        const item = await this.prisma.menuItem.findUnique({
          where: { id: dto.target_id },
          select: { vendor_id: true },
        });
        if (!item) {
          throw new BadRequestException({
            code: 'NOT_FOUND',
            message: 'Menu item not found.',
          });
        }
        vendorId = item.vendor_id;
      } else if (dto.target_type === PromotionTargetType.MENU_CATEGORY) {
        const category = await this.prisma.menuCategory.findUnique({
          where: { id: dto.target_id },
          select: { vendor_id: true },
        });
        if (!category) {
          throw new BadRequestException({
            code: 'NOT_FOUND',
            message: 'Menu category not found.',
          });
        }
        vendorId = category.vendor_id;
      }

      if (vendorId) {
        const mapping = await this.prisma.tenantVendorMapping.findFirst({
          where: { tenant_id: dto.tenant_id, vendor_id: vendorId },
        });

        if (!mapping) {
          // Verify vendor existence before auto-mapping
          // Try both ID and UserID because of common confusion in admin forms
          const vendor = await this.prisma.vendorProfile.findFirst({
            where: { OR: [{ id: vendorId }, { user_id: vendorId }] },
          });

          if (!vendor) {
            this.logger.error(`Failed to create promotion: Target Vendor ID ${vendorId} not found in vendor_profiles.`);
            throw new BadRequestException({
              code: 'INVALID_TARGET',
              message: `The Target ID ${vendorId} does not correspond to a valid Vendor in the system. Please verify the Vendor UUID.`,
            });
          }

          // Use the correct internal VendorProfile ID
          const actualVendorId = vendor.id;
          
          // Re-check mapping with the actual vendor ID
          const actualMapping = await this.prisma.tenantVendorMapping.findFirst({
            where: { tenant_id: dto.tenant_id, vendor_id: actualVendorId },
          });

          if (!actualMapping) {
            this.logger.log(`Auto-creating TenantVendorMapping for vendor ${actualVendorId} (Tenant: ${dto.tenant_id})`);
            await this.prisma.tenantVendorMapping.create({
              data: {
                tenant_id: dto.tenant_id,
                vendor_id: actualVendorId,
                is_visible: true,
                display_order: 99,
                created_by_admin: adminId,
              },
            });
          }
          
          // Ensure we store the correct VendorProfile ID in the promotion record
          if (dto.target_type === PromotionTargetType.VENDOR) {
            dto.target_id = actualVendorId;
          }
        }
      }
    }

    const promotion = await this.prisma.promotion.create({
      data: {
        tenant_id: dto.tenant_id,
        title: dto.title,
        image_url: dto.image_url,
        cta_text: dto.cta_text,
        target_type: dto.target_type,
        target_id: dto.target_id,
        start_at: startAt,
        end_at: endAt,
        display_order: dto.display_order ?? 0,
        created_by: adminId,
      },
    });

    await this.invalidatePromotionCache(dto.tenant_id);
    await this.audit.log({
      userId: adminId,
      tenantId: dto.tenant_id,
      action: AuditAction.PROMOTION_CREATED,
      module: AuditModule.PROMOTIONS,
      targetId: promotion.id,
    });

    return promotion;
  }

  async updatePromotion(
    promotionId: string,
    dto: {
      title?: string;
      image_url?: string;
      cta_text?: string;
      target_type?: PromotionTargetType;
      target_id?: string;
      start_at?: string;
      end_at?: string;
      display_order?: number;
      is_active?: boolean;
    },
    adminId: string,
  ) {
    const existing = await this.prisma.promotion.findUnique({
      where: { id: promotionId },
      select: { id: true, tenant_id: true, start_at: true, end_at: true },
    });
    if (!existing)
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Promotion not found.',
      });

    const startAt = dto.start_at ? new Date(dto.start_at) : existing.start_at;
    const endAt = dto.end_at ? new Date(dto.end_at) : existing.end_at;
    if (!(startAt < endAt)) {
      throw new BadRequestException({
        code: 'VALIDATION_ERROR',
        message: 'start_at must be less than end_at.',
      });
    }

    const updated = await this.prisma.promotion.update({
      where: { id: promotionId },
      data: {
        ...(dto.title !== undefined && { title: dto.title }),
        ...(dto.image_url !== undefined && { image_url: dto.image_url }),
        ...(dto.cta_text !== undefined && { cta_text: dto.cta_text }),
        ...(dto.target_type !== undefined && { target_type: dto.target_type }),
        ...(dto.target_id !== undefined && { target_id: dto.target_id }),
        ...(dto.display_order !== undefined && {
          display_order: dto.display_order,
        }),
        ...(dto.is_active !== undefined && { is_active: dto.is_active }),
        ...(dto.start_at !== undefined && { start_at: startAt }),
        ...(dto.end_at !== undefined && { end_at: endAt }),
      },
    });

    await this.invalidatePromotionCache(existing.tenant_id);
    await this.audit.log({
      userId: adminId,
      tenantId: existing.tenant_id,
      action: AuditAction.PROMOTION_UPDATED,
      module: AuditModule.PROMOTIONS,
      targetId: promotionId,
    });

    return updated;
  }

  async deletePromotion(promotionId: string, adminId: string) {
    const existing = await this.prisma.promotion.findUnique({
      where: { id: promotionId },
      select: { id: true, tenant_id: true },
    });
    if (!existing)
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Promotion not found.',
      });

    await this.prisma.promotion.delete({ where: { id: promotionId } });
    await this.invalidatePromotionCache(existing.tenant_id);
    await this.audit.log({
      userId: adminId,
      tenantId: existing.tenant_id,
      action: AuditAction.PROMOTION_DELETED,
      module: AuditModule.PROMOTIONS,
      targetId: promotionId,
    });

    return { success: true };
  }

  async getPromotionAnalytics(promotionId: string) {
    const promotion = await this.prisma.promotion.findUnique({
      where: { id: promotionId },
      select: { id: true, title: true },
    });
    if (!promotion)
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Promotion not found.',
      });

    const [impressions, clicks] = await Promise.all([
      this.prisma.promotionEvent.count({
        where: {
          promotion_id: promotionId,
          event_type: PromotionEventType.IMPRESSION,
        },
      }),
      this.prisma.promotionEvent.count({
        where: {
          promotion_id: promotionId,
          event_type: PromotionEventType.CLICK,
        },
      }),
    ]);

    return {
      promotion_id: promotion.id,
      title: promotion.title,
      impressions,
      clicks,
      ctr_percent:
        impressions === 0
          ? 0
          : Number(((clicks / impressions) * 100).toFixed(1)),
    };
  }
}
