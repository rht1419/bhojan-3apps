import {
  Injectable,
  NotFoundException,
  BadRequestException,
  ForbiddenException,
  Logger,
  ConflictException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PrismaService } from '../../prisma/prisma.service.js';
import { AuditService } from '../../audit/services/audit.service.js';
import type { UpdateProfileDto } from '../dto/update-profile.dto.js';
import { AuditAction, AuditModule, Prisma } from '@prisma/client';

@Injectable()
export class ProfileService {
  private readonly logger = new Logger(ProfileService.name);

  constructor(
    private prisma: PrismaService,
    private audit: AuditService,
    private config: ConfigService,
  ) {}

  private assertEmployeeTenantAllowed(
    isEmployee: boolean,
    userTenantId: string | null,
    requestedTenantId: string,
  ): void {
    if (isEmployee && userTenantId !== requestedTenantId) {
      throw new ForbiddenException({
        code: 'EMPLOYEE_TENANT_LOCKED',
        message: 'Employees cannot change their tenant.',
      });
    }
  }

  // ── EP-07: Update Profile ──────────────────────────────────────────────────

  async updateProfile(userId: string, dto: UpdateProfileDto) {
    const normalizedEmail =
      typeof dto.email === 'string' && dto.email.trim().length > 0
        ? dto.email.trim().toLowerCase()
        : undefined;

    if (normalizedEmail) {
      const existing = await this.prisma.user.findFirst({
        where: {
          email: normalizedEmail,
          id: { not: userId },
        },
        select: { id: true },
      });
      if (existing) {
        throw new ConflictException({
          code: 'USER_ALREADY_EXISTS',
          message: 'Email is already registered.',
        });
      }
    }

    const [profile] = await Promise.all([
      this.prisma.userProfile.upsert({
        where: { user_id: userId },
        update: {
          ...(dto.full_name !== undefined && { full_name: dto.full_name }),
          ...(dto.department !== undefined && { department: dto.department }),
          ...(dto.floor !== undefined && { floor: dto.floor }),
          ...(dto.building !== undefined && { building: dto.building }),
          ...(dto.preferences !== undefined && {
            preferences: dto.preferences as Prisma.InputJsonValue,
          }),
        },
        create: {
          user_id: userId,
          full_name: dto.full_name ?? '',
          department: dto.department,
          floor: dto.floor,
          building: dto.building,
          ...(dto.preferences !== undefined && {
            preferences: dto.preferences as Prisma.InputJsonValue,
          }),
        },
        select: {
          full_name: true,
          avatar_url: true,
          department: true,
          floor: true,
          building: true,
          preferences: true,
        },
      }),
      dto.full_name
        ? this.prisma.user.update({
            where: { id: userId },
            data: {
              full_name: dto.full_name,
              ...(normalizedEmail && { email: normalizedEmail }),
            },
          })
        : normalizedEmail
          ? this.prisma.user.update({
              where: { id: userId },
              data: { email: normalizedEmail },
            })
          : Promise.resolve(),
    ]);

    await this.audit.log({
      userId,
      action: AuditAction.PROFILE_UPDATED,
      module: AuditModule.AUTH,
    });

    return { profile };
  }

  // ── EP-08: Avatar Upload (Supabase Storage) ────────────────────────────────

  async uploadAvatar(file: Express.Multer.File, userId: string) {
    const supabaseUrl = this.config.getOrThrow<string>('SUPABASE_URL');
    const serviceKey = this.config.getOrThrow<string>(
      'SUPABASE_SERVICE_ROLE_KEY',
    );

    const ext = file.mimetype === 'image/png' ? 'png' : 'jpg';
    const path = `${userId}.${ext}`;

    const uploadUrl = `${supabaseUrl}/storage/v1/object/avatars/${path}`;
    const response = await fetch(uploadUrl, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${serviceKey}`,
        'Content-Type': file.mimetype,
        'x-upsert': 'true',
      },
      body: new Uint8Array(file.buffer),
    });

    if (!response.ok) {
      const body = await response.text();
      this.logger.error(
        `Supabase Storage upload failed: ${response.status} ${body}`,
      );
      throw new BadRequestException({
        code: 'UPLOAD_FAILED',
        message: 'Avatar upload failed.',
      });
    }

    const avatarUrl = `${supabaseUrl}/storage/v1/object/public/avatars/${path}`;

    await this.prisma.userProfile.upsert({
      where: { user_id: userId },
      update: { avatar_url: avatarUrl },
      create: { user_id: userId, full_name: '', avatar_url: avatarUrl },
    });

    await this.audit.log({
      userId,
      action: AuditAction.PROFILE_UPDATED,
      module: AuditModule.AUTH,
      metadata: { field: 'avatar_url' },
    });

    return { avatar_url: avatarUrl };
  }

  // ── EP-95: Set Default Tenant ───────────────────────────────────────────────
  async setDefaultTenant(
    userId: string,
    tenantId: string,
    isEmployee: boolean,
    userTenantId: string | null,
  ) {
    this.assertEmployeeTenantAllowed(isEmployee, userTenantId, tenantId);

    const tenant = await this.prisma.tenant.findFirst({
      where: { id: tenantId, is_active: true },
      select: { id: true },
    });
    if (!tenant) {
      throw new NotFoundException({
        code: 'TENANT_NOT_FOUND',
        message: 'Tenant not found.',
      });
    }

    const updated = await this.prisma.user.update({
      where: { id: userId },
      data: { default_tenant_id: tenantId },
      select: { default_tenant_id: true },
    });

    await this.audit.log({
      userId,
      tenantId,
      action: AuditAction.DEFAULT_TENANT_SET,
      module: AuditModule.DISCOVERY,
    });

    return { success: true, default_tenant_id: updated.default_tenant_id };
  }

  // ── EP-98: Set Default Location ─────────────────────────────────────────────
  async setDefaultLocation(
    userId: string,
    dto: { tenant_id: string; site_id: string; vendor_profile_id?: string },
    isEmployee: boolean,
    userTenantId: string | null,
  ) {
    this.assertEmployeeTenantAllowed(isEmployee, userTenantId, dto.tenant_id);

    const tenant = await this.prisma.tenant.findFirst({
      where: { id: dto.tenant_id, is_active: true },
      select: { id: true },
    });
    if (!tenant) {
      throw new NotFoundException({
        code: 'TENANT_NOT_FOUND',
        message: 'Tenant not found.',
      });
    }

    const site = await this.prisma.tenantSite.findFirst({
      where: { id: dto.site_id, tenant_id: dto.tenant_id, is_active: true },
      select: { id: true },
    });
    if (!site) {
      throw new NotFoundException({
        code: 'SITE_NOT_FOUND',
        message: 'Site not found.',
      });
    }

    if (dto.vendor_profile_id) {
      const vendorMapped = await this.prisma.tenantVendorMapping.findFirst({
        where: {
          tenant_id: dto.tenant_id,
          site_id: dto.site_id,
          vendor_id: dto.vendor_profile_id,
          is_visible: true,
        },
        select: { id: true },
      });
      if (!vendorMapped) {
        throw new BadRequestException({
          code: 'VENDOR_NOT_FOUND',
          message: 'Vendor is not mapped to this site.',
        });
      }
    }

    const updated = await this.prisma.user.update({
      where: { id: userId },
      data: {
        default_tenant_id: dto.tenant_id,
        default_site_id: dto.site_id,
        default_vendor_id: dto.vendor_profile_id ?? null,
      },
      select: {
        default_tenant_id: true,
        default_site_id: true,
        default_vendor_id: true,
      },
    });

    await this.audit.log({
      userId,
      tenantId: dto.tenant_id,
      action: AuditAction.TENANT_SELECTED,
      module: AuditModule.DISCOVERY,
      metadata: {
        site_id: dto.site_id,
        vendor_profile_id: dto.vendor_profile_id ?? null,
      },
    });

    return {
      success: true,
      data: {
        default_tenant_id: updated.default_tenant_id,
        default_site_id: updated.default_site_id,
        default_vendor_id: updated.default_vendor_id,
        message: 'Default location saved.',
      },
    };
  }
}
