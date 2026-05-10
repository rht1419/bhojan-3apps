import {
  Injectable,
  ConflictException,
  Logger,
  BadRequestException,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'crypto';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';
import { AuditService } from '../../audit/services/audit.service.js';
import { OtpService } from '../../otp/services/otp.service.js';
import { CreateVendorDto } from '../dto/create-vendor.dto.js';
import { CompleteVendorDto } from '../dto/complete-vendor.dto.js';
import { CreateSlotDto } from '../../menu/dto/create-slot.dto.js';
import { UpdateSlotDto } from '../../menu/dto/update-slot.dto.js';
import { istToUtc, utcToIst } from '../../menu/services/vendor-hours.service.js';
import {
  AuditAction,
  AuditModule,
  Role,
  SuspensionAction,
  PromotionTargetType,
} from '@prisma/client';

const ACTIVATION_TTL = 86400; // 24 hours

@Injectable()
export class AdminVendorService {
  private readonly logger = new Logger(AdminVendorService.name);

  constructor(
    private prisma: PrismaService,
    private redis: RedisService,
    private audit: AuditService,
    private otp: OtpService,
  ) {}

  private async _findVendorProfile(idOrUserId: string) {
    return this.prisma.vendorProfile.findFirst({
      where: { OR: [{ id: idOrUserId }, { user_id: idOrUserId }] },
      select: { id: true, user_id: true, can_edit_slots: true },
    });
  }

  private buildActivationLink(activationToken: string): string {
    const frontendBase = (
      process.env.APP_URL ?? 'http://localhost:3000'
    ).replace(/\/$/, '');
    return `${frontendBase}/vendor/activate?activation_token=${activationToken}`;
  }

  // ── EP-27: Admin creates vendor ────────────────────────────────────────────

  async createVendor(dto: CreateVendorDto, adminId: string) {
    const existing = await this.prisma.user.findFirst({
      where: { OR: [{ phone: dto.phone }, { email: dto.email }] },
    });
    if (existing) {
      throw new ConflictException({
        code: 'USER_ALREADY_EXISTS',
        message: 'Phone or email already registered.',
      });
    }

    const user = await this.prisma.user.create({
      data: {
        phone: dto.phone,
        email: dto.email,
        full_name: dto.full_name,
        role: Role.VENDOR,
        tenant_id: dto.tenant_id,
        is_active: false,
        is_verified: false,
        is_employee: false,
        vendor_profile: {
          create: {
            business_name: dto.business_name,
            business_address: dto.business_address,
            city: dto.city,
            state: dto.state,
            pincode: dto.pincode,
            gstin: dto.gstin ?? null,
          },
        },
      },
    });

    const activationToken = randomUUID();
    await this.redis.set(
      `activation:${activationToken}`,
      user.id,
      ACTIVATION_TTL,
    );

    const activationLink = this.buildActivationLink(activationToken);
    this.logger.log(
      `[VENDOR-ACTIVATE] email=${dto.email} token=${activationToken}`,
    );
    await this.otp.sendActivationEmail(dto.email, activationLink);

    await this.audit.log({
      userId: adminId,
      tenantId: dto.tenant_id,
      action: AuditAction.VENDOR_REGISTER,
      module: AuditModule.AUTH,
    });

    return {
      vendor_id: user.id,
      message: 'Vendor account created. Activation email sent.',
    };
  }

  // ── List vendors (all / active / pending) ─────────────────────────────────

  async listVendors(status?: string) {
    const whereBase = { role: Role.VENDOR };
    const where =
      status === 'pending'
        ? { ...whereBase, is_active: false, is_verified: false }
        : status === 'active'
          ? {
              ...whereBase,
              is_active: true,
              is_verified: true,
              is_suspended: false,
            }
          : status === 'suspended'
            ? { ...whereBase, is_suspended: true }
            : whereBase;

    const users = await this.prisma.user.findMany({
      where,
      select: {
        id: true,
        phone: true,
        email: true,
        full_name: true,
        tenant_id: true,
        is_active: true,
        is_verified: true,
        is_suspended: true,
        created_at: true,
        vendor_profile: {
          select: {
            business_name: true,
            category: true,
            business_address: true,
            city: true,
            state: true,
            pincode: true,
            gstin: true,
          },
        },
      },
      orderBy: { created_at: 'desc' },
    });

    return users.map((u) => ({
      ...u,
      status: u.is_suspended
        ? 'suspended'
        : u.is_active && u.is_verified
          ? 'active'
          : 'pending',
    }));
  }

  // ── EP-72: List tenant vendor mappings ─────────────────────────────────────
  async getTenantVendors(tenantId: string) {
    const mappings = await this.prisma.tenantVendorMapping.findMany({
      where: { tenant_id: tenantId },
      select: {
        id: true,
        vendor_id: true,
        site_id: true,
        display_order: true,
        is_featured: true,
        is_visible: true,
        site: { select: { id: true, name: true } },
        vendor: {
          select: {
            business_name: true,
            cuisine: true,
            logo_url: true,
            user: {
              select: {
                id: true,
                is_suspended: true,
                is_active: true,
              },
            },
          },
        },
      },
      orderBy: [{ is_featured: 'desc' }, { display_order: 'asc' }],
    });

    console.log(`[DEBUG] Found ${mappings.length} mappings for tenant ${tenantId}`);
    return mappings.map((m) => {
      console.log(`[DEBUG] Vendor ${m.vendor.business_name}: suspended=${m.vendor.user?.is_suspended}, active=${m.vendor.user?.is_active}`);
      return {
        mapping_id: m.id,
      vendor_id: m.vendor_id,
      site_id: m.site_id,
      site_name: m.site?.name ?? null,
      business_name: m.vendor.business_name,
      cuisine: m.vendor.cuisine,
      logo_url: m.vendor.logo_url,
      display_order: m.display_order,
      is_featured: m.is_featured,
      is_visible: m.is_visible,
      is_suspended: m.vendor.user?.is_suspended ?? false,
      is_active_platform: m.vendor.user?.is_active ?? true,
      user_id: m.vendor.user?.id ?? null,
    };
  });
}

  // ── EP-73: List unassigned vendors for tenant ──────────────────────────────
  async getUnassignedVendors(tenantId: string) {
    const assigned = await this.prisma.tenantVendorMapping.findMany({
      where: { tenant_id: tenantId },
      select: { vendor_id: true },
    });
    const assignedIds = assigned.map((a) => a.vendor_id);

    return this.prisma.vendorProfile
      .findMany({
        where: { id: { notIn: assignedIds } },
        select: {
          id: true,
          business_name: true,
          cuisine: true,
          logo_url: true,
        },
        orderBy: { business_name: 'asc' },
      })
      .then((rows) =>
        rows.map((r) => ({
          vendor_id: r.id,
          business_name: r.business_name,
          cuisine: r.cuisine,
          logo_url: r.logo_url,
        })),
      );
  }

  // ── EP-74: Create mapping ──────────────────────────────────────────────────
  async createTenantVendorMapping(
    dto: {
      tenant_id: string;
      vendor_profile_id: string;
      site_id?: string;
      display_order?: number;
      is_featured?: boolean;
      is_visible?: boolean;
    },
    adminId: string,
  ) {
    const duplicate = await this.prisma.tenantVendorMapping.findFirst({
      where: {
        tenant_id: dto.tenant_id,
        vendor_id: dto.vendor_profile_id,
        site_id: dto.site_id ?? null,
      },
      select: { id: true },
    });
    if (duplicate) {
      throw new ConflictException({
        code: 'VALIDATION_ERROR',
        message: 'Mapping already exists.',
      });
    }

    const mapping = await this.prisma.tenantVendorMapping.create({
      data: {
        tenant_id: dto.tenant_id,
        vendor_id: dto.vendor_profile_id,
        site_id: dto.site_id ?? null,
        display_order: dto.display_order ?? 0,
        is_featured: dto.is_featured ?? false,
        is_visible: dto.is_visible ?? true,
        created_by_admin: adminId,
      },
    });

    await this.invalidateVendorListCache(dto.tenant_id, dto.site_id);
    await this.audit.log({
      userId: adminId,
      tenantId: dto.tenant_id,
      action: AuditAction.VENDOR_ASSIGNED,
      module: AuditModule.DISCOVERY,
      targetId: dto.vendor_profile_id,
      metadata: { mapping_id: mapping.id },
    });

    return mapping;
  }

  // ── EP-75 / EP-83: Update mapping ──────────────────────────────────────────
  async updateTenantVendorMapping(
    mappingId: string,
    dto: {
      site_id?: string;
      display_order?: number;
      is_featured?: boolean;
      is_visible?: boolean;
    },
    adminId: string,
  ) {
    const existing = await this.prisma.tenantVendorMapping.findUnique({
      where: { id: mappingId },
      select: {
        id: true,
        tenant_id: true,
        vendor_id: true,
        site_id: true,
        is_visible: true,
      },
    });
    if (!existing)
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Mapping not found.',
      });

    const updated = await this.prisma.tenantVendorMapping.update({
      where: { id: mappingId },
      data: {
        ...(dto.site_id !== undefined && { site_id: dto.site_id }),
        ...(dto.display_order !== undefined && {
          display_order: dto.display_order,
        }),
        ...(dto.is_featured !== undefined && { is_featured: dto.is_featured }),
        ...(dto.is_visible !== undefined && { is_visible: dto.is_visible }),
      },
    });

    await this.invalidateVendorListCache(
      existing.tenant_id,
      existing.site_id ?? undefined,
    );
    if (updated.site_id !== existing.site_id) {
      await this.invalidateVendorListCache(
        existing.tenant_id,
        updated.site_id ?? undefined,
      );
    }

    if (
      dto.is_visible !== undefined &&
      dto.is_visible !== existing.is_visible
    ) {
      await this.audit.log({
        userId: adminId,
        tenantId: existing.tenant_id,
        action: dto.is_visible
          ? AuditAction.VENDOR_UNHIDDEN
          : AuditAction.VENDOR_HIDDEN,
        module: AuditModule.DISCOVERY,
        targetId: existing.vendor_id,
        metadata: { mapping_id: existing.id },
      });
    }

    return updated;
  }

  // ── EP-76: Delete mapping ──────────────────────────────────────────────────
  async deleteTenantVendorMapping(mappingId: string, adminId: string) {
    const existing = await this.prisma.tenantVendorMapping.findUnique({
      where: { id: mappingId },
      select: { id: true, tenant_id: true, vendor_id: true, site_id: true },
    });
    if (!existing)
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Mapping not found.',
      });

    await this.prisma.tenantVendorMapping.delete({ where: { id: mappingId } });
    await this.invalidateVendorListCache(
      existing.tenant_id,
      existing.site_id ?? undefined,
    );

    await this.audit.log({
      userId: adminId,
      tenantId: existing.tenant_id,
      action: AuditAction.VENDOR_REMOVED,
      module: AuditModule.DISCOVERY,
      targetId: existing.vendor_id,
      metadata: { mapping_id: existing.id },
    });

    return { success: true };
  }

  // ── EP-84: Platform-wide vendor visibility ─────────────────────────────────
  async setVendorActive(vendorId: string, isActive: boolean, adminId: string) {
    const vendorUser = await this.prisma.user.findUnique({
      where: { id: vendorId },
      select: { id: true, role: true, tenant_id: true },
    });
    if (!vendorUser || vendorUser.role !== Role.VENDOR) {
      throw new NotFoundException({
        code: 'USER_NOT_FOUND',
        message: 'Vendor not found.',
      });
    }

    await this.prisma.user.update({
      where: { id: vendorId },
      data: { is_active: isActive },
    });

    // Best-effort broad cache invalidation
    const keys = await this.redis.keys('site_vendors:*');
    if (keys.length) await this.redis.del(...keys);

    await this.audit.log({
      userId: adminId,
      tenantId: vendorUser.tenant_id ?? undefined,
      action: isActive
        ? AuditAction.VENDOR_UNHIDDEN
        : AuditAction.VENDOR_HIDDEN,
      module: AuditModule.DISCOVERY,
      targetId: vendorId,
      metadata: { scope: 'PLATFORM' },
    });

    return { success: true };
  }

  private async invalidateVendorListCache(_tenantId: string, siteId?: string) {
    if (siteId) {
      await this.redis.delSiteVendorList(siteId);
    }
  }

  // ── Complete self-registered vendor (admin fills details + sends activation) ─

  async completeVendorRegistration(
    vendorId: string,
    dto: CompleteVendorDto,
    adminId: string,
  ) {
    const vendor = await this.prisma.user.findFirst({
      where: { id: vendorId, role: Role.VENDOR },
      include: { vendor_profile: true },
    });
    if (!vendor)
      throw new NotFoundException({
        code: 'USER_NOT_FOUND',
        message: 'Vendor not found.',
      });
    if (vendor.is_active && vendor.is_verified) {
      throw new BadRequestException({
        code: 'VALIDATION_ERROR',
        message: 'Vendor is already activated.',
      });
    }

    await this.prisma.$transaction([
      this.prisma.vendorProfile.update({
        where: { user_id: vendorId },
        data: {
          business_address: dto.business_address,
          city: dto.city,
          state: dto.state,
          pincode: dto.pincode,
          ...(dto.gstin !== undefined && { gstin: dto.gstin }),
        },
      }),
      this.prisma.user.update({
        where: { id: vendorId },
        data: { tenant_id: dto.tenant_id },
      }),
    ]);

    const activationToken = randomUUID();
    await this.redis.set(
      `activation:${activationToken}`,
      vendorId,
      ACTIVATION_TTL,
    );

    const email = vendor.email ?? '';
    const activationLink = this.buildActivationLink(activationToken);
    this.logger.log(
      `[VENDOR-COMPLETE] vendorId=${vendorId} token=${activationToken}`,
    );
    await this.otp.sendActivationEmail(email, activationLink);

    await this.audit.log({
      userId: adminId,
      tenantId: dto.tenant_id,
      action: AuditAction.VENDOR_REGISTER,
      module: AuditModule.VENDOR,
      targetId: vendorId,
      metadata: { step: 'registration_completed' },
    });

    return { message: 'Vendor profile completed. Activation email sent.' };
  }

  // ── EP-28: Suspend vendor ───────────────────────────────────────────────────
  async suspendVendor(id: string, reason: string, adminId: string) {
    const vendor = await this.prisma.user.findFirst({
      where: {
        OR: [{ id }, { vendor_profile: { id } }],
        role: Role.VENDOR,
      },
      select: {
        id: true,
        is_suspended: true,
        tenant_id: true,
        email: true,
        full_name: true,
        vendor_profile: { select: { id: true } },
      },
    });
    if (!vendor) {
      throw new NotFoundException({
        code: 'USER_NOT_FOUND',
        message: 'Vendor not found.',
      });
    }
    if (vendor.is_suspended) {
      throw new BadRequestException({
        code: 'VALIDATION_ERROR',
        message: 'Vendor is already suspended.',
      });
    }

    if (!vendor.vendor_profile) {
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Vendor profile not found.',
      });
    }

    await this.prisma.user.update({
      where: { id: vendor.id },
      data: { is_suspended: true, suspend_reason: reason },
    });

    const activeSessions = await this.prisma.session.findMany({
      where: { user_id: vendor.id, is_revoked: false },
      select: { id: true, refresh_token: true, expires_at: true },
    });
    await this.prisma.session.updateMany({
      where: { user_id: vendor.id, is_revoked: false },
      data: { is_revoked: true },
    });
    for (const session of activeSessions) {
      const ttl = Math.max(
        0,
        Math.floor((session.expires_at.getTime() - Date.now()) / 1000),
      );
      if (ttl > 0)
        await this.redis.set(`blacklist:${session.refresh_token}`, '1', ttl);
    }

    await this.prisma.vendorSuspensionLog.create({
      data: {
        vendor_id: vendor.vendor_profile.id,
        action: SuspensionAction.SUSPENDED,
        reason,
        actioned_by: adminId,
      },
    });

    await this.audit.log({
      userId: adminId,
      tenantId: vendor.tenant_id ?? undefined,
      action: AuditAction.VENDOR_SUSPENDED,
      module: AuditModule.VENDOR,
      targetId: vendor.id,
      metadata: { reason, email: vendor.email, full_name: vendor.full_name },
    });

    return { message: 'Vendor suspended successfully.' };
  }

  // ── Vendor Documents ───────────────────────────────────────────────────────

  async getVendorDocuments(vendorId: string) {
    const docs = await this.prisma.vendorDocument.findMany({
      where: { vendor_id: vendorId },
      orderBy: { created_at: 'asc' },
    });
    return { documents: docs };
  }

  async verifyDocument(
    documentId: string,
    adminId: string,
    action: 'VERIFY' | 'REJECT',
  ) {
    const doc = await this.prisma.vendorDocument.findUnique({
      where: { id: documentId },
    });
    if (!doc)
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Document not found.',
      });

    const updated = await this.prisma.vendorDocument.update({
      where: { id: documentId },
      data: {
        status: action === 'VERIFY' ? 'VERIFIED' : 'REJECTED',
        verified_by: adminId,
        verified_at: new Date(),
      },
    });

    await this.audit.log({
      userId: adminId,
      action: AuditAction.PROFILE_UPDATED,
      module: AuditModule.VENDOR,
      targetId: doc.vendor_id,
      metadata: { document_id: documentId, action },
    });

    return { document: updated };
  }

  // ── EP-29: Reactivate vendor ────────────────────────────────────────────────
  async reactivateVendor(id: string, reason: string, adminId: string) {
    const vendor = await this.prisma.user.findFirst({
      where: {
        OR: [{ id }, { vendor_profile: { id } }],
        role: Role.VENDOR,
      },
      select: {
        id: true,
        is_suspended: true,
        tenant_id: true,
        email: true,
        full_name: true,
        vendor_profile: { select: { id: true } },
      },
    });
    if (!vendor) {
      throw new NotFoundException({
        code: 'USER_NOT_FOUND',
        message: 'Vendor not found.',
      });
    }
    if (!vendor.is_suspended) {
      throw new BadRequestException({
        code: 'VALIDATION_ERROR',
        message: 'Vendor is not currently suspended.',
      });
    }

    if (!vendor.vendor_profile) {
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Vendor profile not found.',
      });
    }

    await this.prisma.user.update({
      where: { id: vendor.id },
      data: { is_suspended: false, suspend_reason: null },
    });

    await this.prisma.vendorSuspensionLog.create({
      data: {
        vendor_id: vendor.vendor_profile.id,
        action: SuspensionAction.REACTIVATED,
        reason,
        actioned_by: adminId,
      },
    });

    await this.audit.log({
      userId: adminId,
      tenantId: vendor.tenant_id ?? undefined,
      action: AuditAction.VENDOR_REACTIVATED,
      module: AuditModule.VENDOR,
      targetId: vendor.id,
      metadata: { reason, email: vendor.email, full_name: vendor.full_name },
    });

    return { message: 'Reactivated successfully.' };
  }

  async getVendorCategories(vendorId: string) {
    const profile = await this._findVendorProfile(vendorId);
    if (!profile) throw new NotFoundException('Vendor profile not found');
    return this.prisma.menuCategory.findMany({
      where: { vendor_id: profile.id, is_active: true },
      select: { id: true, name: true },
      orderBy: { display_order: 'asc' },
    });
  }

  async getVendorSlots(vendorId: string) {
    const vendor = await this._findVendorProfile(vendorId);
    if (!vendor) {
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Vendor profile not found.',
      });
    }
    const slots = await this.prisma.vendorScheduleSlot.findMany({
      where: { vendor_id: vendor.id },
      include: {
        slot_categories: {
          include: { category: { select: { id: true, name: true } } },
        },
      },
      orderBy: { start_time: 'asc' },
    });
    return {
      can_edit_slots: vendor.can_edit_slots,
      slots: slots.map((s) => ({
        id: s.id,
        days_of_week: s.days_of_week,
        start_time_ist: utcToIst(s.start_time),
        end_time_ist: utcToIst(s.end_time),
        label: s.label,
        categories: s.slot_categories.map((sc) => ({
          id: sc.category.id,
          name: sc.category.name,
        })),
      })),
    };
  }

  async createVendorSlot(vendorId: string, dto: CreateSlotDto) {
    const profile = await this._findVendorProfile(vendorId);
    if (!profile) throw new NotFoundException('Vendor profile not found');

    const slot = await this.prisma.vendorScheduleSlot.create({
      data: {
        vendor_id: profile.id,
        days_of_week: dto.days_of_week,
        start_time: istToUtc(dto.start_time_ist),
        end_time: istToUtc(dto.end_time_ist),
        label: dto.label,
        slot_categories: {
          create: dto.category_ids.map((cid) => ({ category_id: cid })),
        },
      },
      include: {
        slot_categories: {
          include: { category: { select: { id: true, name: true } } },
        },
      },
    });
    await this.clearVendorMenuCache(vendorId);
    return {
      id: slot.id,
      days_of_week: slot.days_of_week,
      start_time_ist: utcToIst(slot.start_time),
      end_time_ist: utcToIst(slot.end_time),
      label: slot.label,
      categories: slot.slot_categories.map((sc) => ({
        id: sc.category.id,
        name: sc.category.name,
      })),
    };
  }

  async updateVendorSlot(vendorId: string, slotId: string, dto: UpdateSlotDto) {
    await this.assertSlotBelongsToVendor(vendorId, slotId);
    await this.prisma.vendorScheduleSlot.update({
      where: { id: slotId },
      data: {
        ...(dto.days_of_week !== undefined && { days_of_week: dto.days_of_week }),
        ...(dto.start_time_ist && { start_time: istToUtc(dto.start_time_ist) }),
        ...(dto.end_time_ist && { end_time: istToUtc(dto.end_time_ist) }),
        ...(dto.label !== undefined && { label: dto.label }),
        ...(dto.category_ids !== undefined && {
          slot_categories: {
            deleteMany: {},
            create: dto.category_ids.map((cid) => ({ category_id: cid })),
          },
        }),
      },
    });
    await this.clearVendorMenuCache(vendorId);
    return this.getVendorSlots(vendorId);
  }

  async deleteVendorSlot(vendorId: string, slotId: string) {
    await this.assertSlotBelongsToVendor(vendorId, slotId);
    await this.prisma.vendorScheduleSlot.delete({ where: { id: slotId } });
    await this.clearVendorMenuCache(vendorId);
    return { message: 'Slot deleted' };
  }

  private async assertSlotBelongsToVendor(vendorId: string, slotId: string) {
    const profile = await this._findVendorProfile(vendorId);
    if (!profile) throw new NotFoundException('Vendor profile not found');

    const slot = await this.prisma.vendorScheduleSlot.findUnique({
      where: { id: slotId },
      select: { id: true, vendor_id: true },
    });
    if (!slot) {
      throw new NotFoundException({
        code: 'NOT_FOUND',
        message: 'Slot not found.',
      });
    }
    if (slot.vendor_id !== profile.id) {
      throw new BadRequestException({
        code: 'VALIDATION_ERROR',
        message: 'Slot does not belong to this vendor.',
      });
    }
  }

  private async clearVendorMenuCache(vendorId: string) {
    const profile = await this._findVendorProfile(vendorId);
    if (!profile) return;
    const keys = await this.redis.keys(`menu:${profile.id}:*`);
    if (keys.length) await this.redis.del(...keys);
  }

  async setVendorSlotAccess(vendorId: string, canEdit: boolean) {
    const profile = await this._findVendorProfile(vendorId);
    if (!profile) throw new NotFoundException('Vendor profile not found');

    await this.prisma.vendorProfile.update({
      where: { id: profile.id },
      data: { can_edit_slots: canEdit },
    });
    return { can_edit_slots: canEdit };
  }

  // ── ORD-15: Get vendor capacity ────────────────────────────────────────────
  async getVendorCapacity(vendorId: string) {
    const profile = await this.prisma.vendorProfile.findFirst({
      where: { OR: [{ id: vendorId }, { user_id: vendorId }] },
      select: {
        id: true,
        accepts_orders: true,
        settings: { select: { order_limits: true } },
      },
    });
    if (!profile) throw new NotFoundException({ code: 'NOT_FOUND', message: 'Vendor profile not found.' });
    const limits = profile.settings?.order_limits as Record<string, unknown> | null ?? null;
    const maxParallel = (limits?.concurrent_max ?? limits?.max_parallel_preparing ?? null) as number | null;
    return { accepts_orders: profile.accepts_orders, max_parallel: maxParallel };
  }

  // ── ORD-15: Override vendor capacity ───────────────────────────────────────
  async overrideCapacity(
    vendorId: string,
    dto: { accepts_orders?: boolean; max_parallel?: number },
    adminId: string,
  ) {
    const profile = await this.prisma.vendorProfile.findFirst({
      where: { OR: [{ id: vendorId }, { user_id: vendorId }] },
      select: { id: true, user: { select: { tenant_id: true } } },
    });
    if (!profile) throw new NotFoundException({ code: 'NOT_FOUND', message: 'Vendor profile not found.' });

    if (dto.accepts_orders !== undefined) {
      await this.prisma.vendorProfile.update({
        where: { id: profile.id },
        data: { accepts_orders: dto.accepts_orders },
      });
    }

    if (dto.max_parallel !== undefined) {
      const existing = await this.prisma.vendorSettings.findUnique({
        where: { vendor_id: profile.id },
        select: { order_limits: true },
      });
      const currentLimits = (existing?.order_limits as Record<string, unknown> | null) ?? {};
      await this.prisma.vendorSettings.upsert({
        where: { vendor_id: profile.id },
        create: {
          vendor_id: profile.id,
          order_limits: { ...currentLimits, concurrent_max: dto.max_parallel },
        },
        update: {
          order_limits: { ...currentLimits, concurrent_max: dto.max_parallel },
        },
      });
    }

    // Flush menu cache so updated accepts_orders propagates immediately
    const keys = await this.redis.keys(`menu:${profile.id}:*`);
    if (keys.length) await this.redis.del(...keys);

    await this.audit.log({
      userId: adminId,
      tenantId: profile.user?.tenant_id ?? undefined,
      action: AuditAction.PROFILE_UPDATED,
      module: AuditModule.VENDOR,
      targetId: profile.id,
      metadata: { capacity_override: dto },
    });

    return this.getVendorCapacity(profile.id);
  }

  // ── EP-79: Menu Curation ───────────────────────────────────────────────────

  async getMenuCuration(tenantId: string, vendorId?: string) {
    let where: any = { is_active: true };
    if (vendorId) {
      where.vendor_id = vendorId;
    } else {
      // Find all vendors assigned to this tenant
      const assignments = await this.prisma.tenantVendorMapping.findMany({
        where: { tenant_id: tenantId },
        select: { vendor_id: true },
      });
      const vendorIds = assignments.map((a) => a.vendor_id);
      where.vendor_id = { in: vendorIds };
    }

    const items = await this.prisma.menuItem.findMany({
      where,
      include: {
        category: { include: { vendor_profile: true } },
        constraints: { where: { tenant_id: tenantId } },
      },
      orderBy: [{ category: { display_order: 'asc' } }, { display_order: 'asc' }],
    });

    return items.map((i) => ({
      id: i.constraints[0]?.id || '',
      menu_item_id: i.id,
      name: i.name,
      category_name: i.category.name,
      vendor_name: i.category.vendor_profile.business_name,
      price: Number(i.base_price),
      food_type: i.food_type,
      is_available: i.is_available,
      is_visible: i.constraints[0]?.is_visible ?? true,
      force_oos: i.constraints[0]?.force_oos ?? false,
      max_qty_per_item: i.constraints[0]?.max_qty_per_item || null,
    }));
  }

  async createMenuConstraint(dto: any, adminId: string) {
    return this.prisma.menuConstraint.create({
      data: {
        tenant_id: dto.tenant_id,
        vendor_id: dto.vendor_id,
        item_id: dto.item_id,
        is_visible: dto.is_visible ?? true,
        force_oos: dto.force_oos ?? false,
        max_qty_per_item: dto.max_qty || null,
        created_by: adminId,
      },
    });
  }

  async updateMenuConstraint(constraintId: string, dto: any, adminId: string) {
    return this.prisma.menuConstraint.update({
      where: { id: constraintId },
      data: {
        ...(dto.is_visible !== undefined && { is_visible: dto.is_visible }),
        ...(dto.force_oos !== undefined && { force_oos: dto.force_oos }),
        ...(dto.max_qty !== undefined && { max_qty_per_item: dto.max_qty }),
        created_by: adminId,
      },
    });
  }

}
