import {
  Injectable,
  NotFoundException,
  ForbiddenException,
  BadRequestException,
  ConflictException,
} from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';

@Injectable()
export class TenantsService {
  constructor(
    private prisma: PrismaService,
    private redis: RedisService,
  ) {}

  // EP-35 — GET /tenants (optional ?company_code=CAPG filters to one tenant)
  async findAllActive(companyCode?: string) {
    const normalized = companyCode?.trim().toUpperCase();
    const tenants = await this.prisma.tenant.findMany({
      where: {
        is_active: true,
        ...(normalized ? { company_code: normalized } : {}),
      },
      select: {
        id: true,
        name: true,
        company_code: true,
        logo_url: true,
        settings: {
          select: {
            meal_window_start: true,
            meal_window_end: true,
          },
        },
      },
      orderBy: { name: 'asc' },
    });

    return tenants.map((t) => ({
      id: t.id,
      name: t.name,
      company_code: t.company_code,
      logo_url: t.logo_url,
      has_active_cafeteria: !!(
        t.settings?.meal_window_start && t.settings?.meal_window_end
      ),
    }));
  }

  // EP-36 — GET /tenants/:id/settings
  async getSettings(tenantId: string) {
    const tenant = await this.prisma.tenant.findFirst({
      where: { id: tenantId, is_active: true },
      include: { settings: true },
    });

    if (!tenant) {
      throw new NotFoundException({
        code: 'TENANT_NOT_FOUND',
        message: 'Tenant not found.',
      });
    }

    const s = tenant.settings;
    return {
      tenant_id: tenant.id,
      subsidy_per_meal: s?.subsidy_per_meal ?? null,
      subsidy_type: s?.subsidy_type ?? null,
      meal_window_start: s?.meal_window_start ?? null,
      meal_window_end: s?.meal_window_end ?? null,
      ordering_windows: s?.ordering_windows ?? null,
      is_discovery_enabled: s?.is_discovery_enabled ?? true,
      allowed_meal_types: s?.allowed_meal_types ?? null,
      wallet_enabled: s?.wallet_enabled ?? false,
      max_wallet_balance: s?.max_wallet_balance ?? null,
    };
  }

  // EP-37 — POST /tenants/validate
  async validate(tenantId: string) {
    const tenant = await this.prisma.tenant.findFirst({
      where: { id: tenantId },
      include: { settings: true },
    });

    if (!tenant || !tenant.is_active) {
      throw new ForbiddenException({
        code: 'TENANT_CLOSED',
        message: 'Registrations paused for this location.',
      });
    }

    return { is_open: true, message: 'Tenant accepting registrations' };
  }

  // EP-96 — GET /tenants/:tenantId/sites
  async getTenantSites(tenantId: string) {
    const tenant = await this.prisma.tenant.findUnique({
      where: { id: tenantId },
      select: { id: true, is_active: true },
    });
    if (!tenant || !tenant.is_active) {
      throw new NotFoundException({
        code: 'TENANT_NOT_FOUND',
        message: 'Tenant not found.',
      });
    }

    const cacheKey = `tenant_sites:${tenantId}`;
    const cached = await this.redis.get(cacheKey);
    if (cached) {
      return JSON.parse(cached) as { data: Array<Record<string, unknown>> };
    }

    const sites = await this.prisma.tenantSite.findMany({
      where: { tenant_id: tenantId, is_active: true },
      select: {
        id: true,
        name: true,
        city: true,
        building: true,
        floor: true,
        display_order: true,
      },
      orderBy: [{ display_order: 'asc' }, { name: 'asc' }],
    });

    const counts = await this.prisma.tenantVendorMapping.groupBy({
      by: ['site_id'],
      where: {
        tenant_id: tenantId,
        is_visible: true,
        site_id: { in: sites.map((s) => s.id) },
      },
      _count: { site_id: true },
    });

    const countBySite = new Map(
      counts.map((c) => [c.site_id, c._count.site_id]),
    );

    const response = {
      data: sites.map((site) => ({
        ...site,
        vendor_count: countBySite.get(site.id) ?? 0,
      })),
    };

    await this.redis.set(cacheKey, JSON.stringify(response), 300);
    return response;
  }

  // EP-99 — POST /admin/tenants/:tenantId/sites
  async createTenantSite(
    tenantId: string,
    dto: {
      name: string;
      city?: string;
      building?: string;
      floor?: string;
      address?: string;
      display_order?: number;
    },
  ) {
    const tenant = await this.prisma.tenant.findUnique({
      where: { id: tenantId },
      select: { id: true },
    });
    if (!tenant) {
      throw new NotFoundException({
        code: 'TENANT_NOT_FOUND',
        message: 'Tenant not found.',
      });
    }

    const duplicate = await this.prisma.tenantSite.findFirst({
      where: { tenant_id: tenantId, name: dto.name.trim() },
      select: { id: true },
    });
    if (duplicate) {
      throw new ConflictException({
        code: 'SITE_NAME_DUPLICATE',
        message: 'Site name already exists for this tenant.',
      });
    }

    const site = await this.prisma.tenantSite.create({
      data: {
        tenant_id: tenantId,
        name: dto.name.trim(),
        city: dto.city?.trim(),
        building: dto.building?.trim(),
        floor: dto.floor?.trim(),
        address: dto.address?.trim(),
        display_order: dto.display_order ?? 0,
      },
      select: { id: true, name: true },
    });

    await this.redis.del(`tenant_sites:${tenantId}`);
    return { success: true, data: site };
  }

  // EP-100 — PATCH /admin/tenants/:tenantId/sites/:siteId
  async updateTenantSite(
    tenantId: string,
    siteId: string,
    dto: {
      name?: string;
      city?: string;
      building?: string;
      floor?: string;
      address?: string;
      display_order?: number;
      is_active?: boolean;
    },
  ) {
    const site = await this.prisma.tenantSite.findFirst({
      where: { id: siteId, tenant_id: tenantId },
      select: { id: true },
    });
    if (!site) {
      throw new NotFoundException({
        code: 'SITE_NOT_FOUND',
        message: 'Site not found.',
      });
    }

    if (dto.name) {
      const duplicate = await this.prisma.tenantSite.findFirst({
        where: {
          tenant_id: tenantId,
          name: dto.name.trim(),
          id: { not: siteId },
        },
        select: { id: true },
      });
      if (duplicate) {
        throw new ConflictException({
          code: 'SITE_NAME_DUPLICATE',
          message: 'Site name already exists for this tenant.',
        });
      }
    }

    const updated = await this.prisma.tenantSite.update({
      where: { id: siteId },
      data: {
        ...(dto.name !== undefined && { name: dto.name.trim() }),
        ...(dto.city !== undefined && { city: dto.city?.trim() || null }),
        ...(dto.building !== undefined && {
          building: dto.building?.trim() || null,
        }),
        ...(dto.floor !== undefined && { floor: dto.floor?.trim() || null }),
        ...(dto.address !== undefined && {
          address: dto.address?.trim() || null,
        }),
        ...(dto.display_order !== undefined && {
          display_order: dto.display_order,
        }),
        ...(dto.is_active !== undefined && { is_active: dto.is_active }),
      },
      select: {
        id: true,
        name: true,
        city: true,
        building: true,
        floor: true,
        address: true,
        display_order: true,
        is_active: true,
      },
    });

    await this.redis.del(`tenant_sites:${tenantId}`);
    await this.redis.delSiteVendorList(siteId);
    return { success: true, data: updated };
  }

  // EP-101 — DELETE /admin/tenants/:tenantId/sites/:siteId (soft delete)
  async deactivateTenantSite(tenantId: string, siteId: string) {
    const site = await this.prisma.tenantSite.findFirst({
      where: { id: siteId, tenant_id: tenantId },
      select: { id: true, is_active: true },
    });
    if (!site) {
      throw new NotFoundException({
        code: 'SITE_NOT_FOUND',
        message: 'Site not found.',
      });
    }
    if (!site.is_active) {
      throw new BadRequestException({
        code: 'VALIDATION_ERROR',
        message: 'Site is already deactivated.',
      });
    }

    await this.prisma.tenantSite.update({
      where: { id: siteId },
      data: { is_active: false },
    });

    await this.redis.del(`tenant_sites:${tenantId}`);
    await this.redis.delSiteVendorList(siteId);

    return { success: true, message: 'Site deactivated.' };
  }

  // EP-78 — PATCH /admin/tenants/:tenantId/settings
  async updateSettings(tenantId: string, dto: any) {
    const tenant = await this.prisma.tenant.findUnique({
      where: { id: tenantId },
      include: { settings: true },
    });

    if (!tenant) {
      throw new NotFoundException({
        code: 'TENANT_NOT_FOUND',
        message: 'Tenant not found.',
      });
    }

    const updated = await this.prisma.tenantSettings.upsert({
      where: { tenant_id: tenantId },
      create: {
        tenant_id: tenantId,
        subsidy_per_meal: dto.subsidy_per_meal ?? 0,
        subsidy_type: dto.subsidy_type || 'FLAT',
        is_discovery_enabled: dto.is_discovery_enabled ?? true,
        ordering_windows: dto.ordering_windows || [],
        allowed_meal_types: dto.allowed_meal_types || [],
      },
      update: {
        ...(dto.subsidy_per_meal !== undefined && {
          subsidy_per_meal: dto.subsidy_per_meal,
        }),
        ...(dto.subsidy_type !== undefined && {
          subsidy_type: dto.subsidy_type,
        }),
        ...(dto.is_discovery_enabled !== undefined && {
          is_discovery_enabled: dto.is_discovery_enabled,
        }),
        ...(dto.ordering_windows !== undefined && {
          ordering_windows: dto.ordering_windows,
        }),
        ...(dto.allowed_meal_types !== undefined && {
          allowed_meal_types: dto.allowed_meal_types,
        }),
      },
    });

    return updated;
  }
}
