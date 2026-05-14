import {
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AuditAction, AuditModule, Prisma, type TenantSsoConfig } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import { AuditService } from '../../audit/services/audit.service.js';
import { CreateSsoConfigDto } from '../dto/create-sso-config.dto.js';
import { UpdateSsoConfigDto } from '../dto/update-sso-config.dto.js';

type TenantSsoConfigPublic = Omit<TenantSsoConfig, 'client_secret'>;

function stripClientSecret<T extends { client_secret: string }>(row: T): Omit<T, 'client_secret'> {
  const { client_secret: _omit, ...rest } = row;
  return rest;
}

@Injectable()
export class SsoConfigService {
  constructor(
    private prisma: PrismaService,
    private audit: AuditService,
  ) {}

  async create(dto: CreateSsoConfigDto, actorUserId: string): Promise<TenantSsoConfigPublic> {
    const tenant = await this.prisma.tenant.findUnique({ where: { id: dto.tenant_id } });
    if (!tenant) {
      throw new NotFoundException({ code: 'TENANT_NOT_FOUND', message: 'Tenant not found.' });
    }

    const existing = await this.prisma.tenantSsoConfig.findUnique({
      where: { tenant_id: dto.tenant_id },
    });
    if (existing) {
      throw new ConflictException({ code: 'SSO_CONFIG_EXISTS', message: 'SSO is already configured for this tenant.' });
    }

    const attributeMap = (dto.attribute_map ?? {}) as Prisma.InputJsonValue;

    const created = await this.prisma.tenantSsoConfig.create({
      data: {
        tenant_id: dto.tenant_id,
        provider: dto.provider,
        client_id: dto.client_id,
        client_secret: dto.client_secret,
        discovery_url: dto.discovery_url,
        attribute_map: attributeMap,
      },
    });

    await this.audit.log({
      userId: actorUserId,
      tenantId: dto.tenant_id,
      action: AuditAction.SSO_CONFIG_CREATED,
      module: AuditModule.SSO,
      targetId: created.id,
      metadata: { tenant_id: dto.tenant_id, provider: dto.provider },
    });

    return stripClientSecret(created);
  }

  async findByTenant(tenantId: string): Promise<TenantSsoConfigPublic> {
    const row = await this.prisma.tenantSsoConfig.findUnique({
      where: { tenant_id: tenantId },
    });
    if (!row) {
      throw new NotFoundException({ code: 'SSO_CONFIG_NOT_FOUND', message: 'No SSO configuration for this tenant.' });
    }
    return stripClientSecret(row);
  }

  async update(tenantId: string, dto: UpdateSsoConfigDto, actorUserId: string): Promise<TenantSsoConfigPublic> {
    const existing = await this.prisma.tenantSsoConfig.findUnique({ where: { tenant_id: tenantId } });
    if (!existing) {
      throw new NotFoundException({ code: 'SSO_CONFIG_NOT_FOUND', message: 'No SSO configuration for this tenant.' });
    }

    const data: Prisma.TenantSsoConfigUpdateInput = {};
    if (dto.provider !== undefined) data.provider = dto.provider;
    if (dto.client_id !== undefined) data.client_id = dto.client_id;
    if (dto.client_secret !== undefined) data.client_secret = dto.client_secret;
    if (dto.discovery_url !== undefined) data.discovery_url = dto.discovery_url;
    if (dto.attribute_map !== undefined) data.attribute_map = dto.attribute_map as Prisma.InputJsonValue;

    const updated = await this.prisma.tenantSsoConfig.update({
      where: { tenant_id: tenantId },
      data,
    });

    await this.audit.log({
      userId: actorUserId,
      tenantId: tenantId,
      action: AuditAction.SSO_CONFIG_UPDATED,
      module: AuditModule.SSO,
      targetId: updated.id,
      metadata: { tenant_id: tenantId },
    });

    return stripClientSecret(updated);
  }

  async disable(tenantId: string, actorUserId: string): Promise<{ message: string }> {
    const existing = await this.prisma.tenantSsoConfig.findUnique({ where: { tenant_id: tenantId } });
    if (!existing) {
      throw new NotFoundException({ code: 'SSO_CONFIG_NOT_FOUND', message: 'No SSO configuration for this tenant.' });
    }

    await this.prisma.tenantSsoConfig.update({
      where: { tenant_id: tenantId },
      data: { is_active: false },
    });

    await this.audit.log({
      userId: actorUserId,
      tenantId: tenantId,
      action: AuditAction.SSO_CONFIG_DELETED,
      module: AuditModule.SSO,
      targetId: existing.id,
      metadata: { tenant_id: tenantId },
    });

    return { message: 'SSO disabled for tenant. Employees will use OTP login.' };
  }

  async listDeactivations(tenantId?: string) {
    return this.prisma.ssoDeactivationEvent.findMany({
      where: tenantId ? { tenant_id: tenantId } : {},
      orderBy: { created_at: 'desc' },
      select: {
        id: true,
        user_id: true,
        tenant_id: true,
        trigger: true,
        idp_error: true,
        notified_admins: true,
        created_at: true,
        user: { select: { email: true, full_name: true } },
      },
    });
  }
}
