import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { Issuer, errors } from 'openid-client';
import {
  AuditAction,
  AuditModule,
  type TenantSsoConfig,
  type User,
} from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';
import { AuditService } from '../../audit/services/audit.service.js';
import { AuthService } from '../../auth/services/auth.service.js';
import { SsoNotificationService } from './sso-notification.service.js';
import type { SsoWebhookDto } from '../dto/sso-webhook.dto.js';

const SSO_STATE_TTL_SEC = 600;

type AttributeMap = Record<string, string>;

function parseAttributeMap(json: unknown): AttributeMap {
  if (!json || typeof json !== 'object' || Array.isArray(json)) return {};
  const out: AttributeMap = {};
  for (const [k, v] of Object.entries(json as Record<string, unknown>)) {
    if (typeof v === 'string') out[k] = v;
  }
  return out;
}

function claimString(claims: Record<string, unknown>, key: string): string | undefined {
  const v = claims[key];
  return typeof v === 'string' ? v : undefined;
}

@Injectable()
export class SsoService {
  private readonly logger = new Logger(SsoService.name);

  constructor(
    private prisma: PrismaService,
    private redis: RedisService,
    private audit: AuditService,
    private auth: AuthService,
    private ssoNotification: SsoNotificationService,
  ) {}

  private getCallbackUrl(): string {
    const base = process.env.CALLBACK_BASE_URL ?? 'http://localhost:3000';
    return `${base.replace(/\/$/, '')}/sso/callback/oidc`;
  }

  private async buildOidcClient(config: TenantSsoConfig) {
    const issuer = await Issuer.discover(config.discovery_url);
    const callbackUrl = this.getCallbackUrl();
    const client = new issuer.Client({
      client_id: config.client_id,
      client_secret: config.client_secret,
      redirect_uris: [callbackUrl],
      response_types: ['code'],
    });
    return { client, callbackUrl };
  }

  async initiateLogin(emailInput: string, ip?: string): Promise<{ redirectUrl: string }> {
    const email = emailInput.trim().toLowerCase();
    const at = email.indexOf('@');
    const domain = at > -1 ? email.slice(at + 1) : '';
    if (!domain) {
      throw new BadRequestException({ code: 'INVALID_EMAIL', message: 'Invalid email address.' });
    }

    const tenant = await this.prisma.tenant.findUnique({
      where: { domain },
    });
    if (!tenant) {
      throw new NotFoundException({
        code: 'TENANT_NOT_FOUND',
        message: 'No tenant registered for this email domain.',
        fallback: 'OTP',
      });
    }

    const config = await this.prisma.tenantSsoConfig.findUnique({
      where: { tenant_id: tenant.id },
    });
    if (!config || !config.is_active) {
      throw new NotFoundException({
        code: 'SSO_NOT_CONFIGURED',
        message: 'SSO is not configured for your organization.',
        fallback: 'OTP',
      });
    }

    const { client, callbackUrl } = await this.buildOidcClient(config);
    const state = randomUUID();
    const payload = JSON.stringify({ tenantId: tenant.id, domain });
    await this.redis.set(`sso:state:${state}`, payload, SSO_STATE_TTL_SEC);

    const redirectUrl = client.authorizationUrl({
      scope: 'openid email profile',
      state,
      redirect_uri: callbackUrl,
    });

    await this.audit.log({
      tenantId: tenant.id,
      action: AuditAction.SSO_LOGIN_INITIATED,
      module: AuditModule.SSO,
      ipAddress: ip,
      metadata: { domain },
    });

    return { redirectUrl };
  }

  async handleCallback(
    code: string | undefined,
    state: string | undefined,
    ip?: string,
    device?: string,
  ): Promise<{ accessToken: string; refreshToken: string }> {
    if (!code?.length || !state?.length) {
      throw new UnauthorizedException({ code: 'SSO_STATE_INVALID', message: 'Missing code or state.' });
    }

    const raw = await this.redis.get(`sso:state:${state}`);
    if (!raw) {
      throw new UnauthorizedException({ code: 'SSO_STATE_INVALID', message: 'Invalid or expired SSO state.' });
    }
    await this.redis.del(`sso:state:${state}`);

    let parsed: { tenantId: string; domain: string };
    try {
      parsed = JSON.parse(raw) as { tenantId: string; domain: string };
    } catch {
      throw new UnauthorizedException({ code: 'SSO_STATE_INVALID', message: 'Invalid SSO state payload.' });
    }

    const config = await this.prisma.tenantSsoConfig.findUnique({
      where: { tenant_id: parsed.tenantId },
    });
    if (!config || !config.is_active) {
      throw new UnauthorizedException({
        code: 'SSO_NOT_CONFIGURED',
        message: 'SSO is not active for this tenant.',
        fallback: 'OTP',
      });
    }

    const { client, callbackUrl } = await this.buildOidcClient(config);

    let tokenSet;
    try {
      tokenSet = await client.callback(callbackUrl, { code, state }, { state });
    } catch (e: unknown) {
      const reason = e instanceof Error ? e.message : String(e);
      this.logger.warn(`OIDC callback exchange failed: ${reason}`);
      await this.audit.log({
        tenantId: parsed.tenantId,
        action: AuditAction.SSO_LOGIN_FAILED,
        module: AuditModule.SSO,
        metadata: {
          reason,
          op_error: e instanceof errors.OPError ? (e as errors.OPError).error : undefined,
        },
      });
      throw new UnauthorizedException({
        code: 'SSO_CALLBACK_FAILED',
        message: 'SSO authentication failed.',
        fallback: 'OTP',
      });
    }

    let claims: Record<string, unknown>;
    try {
      claims = tokenSet.claims() as Record<string, unknown>;
    } catch (err) {
      this.logger.error('Failed to parse ID token claims', err);
      throw new UnauthorizedException({ code: 'SSO_NO_EMAIL_IN_TOKEN', message: 'Invalid identity token.' });
    }

    const map = parseAttributeMap(config.attribute_map);
    const emailField = map.email ?? 'email';
    const rawEmail =
      claimString(claims, emailField) ??
      claimString(claims, 'email') ??
      claimString(claims, 'upn');
    if (!rawEmail) {
      await this.audit.log({
        tenantId: parsed.tenantId,
        action: AuditAction.SSO_LOGIN_FAILED,
        module: AuditModule.SSO,
      });
      throw new UnauthorizedException({ code: 'SSO_NO_EMAIL_IN_TOKEN', message: 'Email claim missing from identity token.' });
    }
    const emailNorm = rawEmail.trim().toLowerCase();

    const sub = claimString(claims, 'sub');
    if (!sub) {
      await this.audit.log({
        tenantId: parsed.tenantId,
        action: AuditAction.SSO_LOGIN_FAILED,
        module: AuditModule.SSO,
      });
      throw new UnauthorizedException({ code: 'SSO_NO_SUB_IN_TOKEN', message: 'Subject claim missing from identity token.' });
    }

    const user = await this.prisma.user.findFirst({
      where: {
        email: emailNorm,
        tenant_id: parsed.tenantId,
        is_deleted: false,
      },
    });

    if (!user) {
      await this.audit.log({
        tenantId: parsed.tenantId,
        action: AuditAction.SSO_LOGIN_FAILED,
        module: AuditModule.SSO,
        metadata: { email: emailNorm },
      });
      throw new UnauthorizedException({
        code: 'SSO_USER_NOT_REGISTERED',
        message: 'Your account is not registered in Bhojan. Contact your admin.',
        fallback: 'OTP',
      });
    }

    if (!user.is_active || user.is_suspended) {
      await this.audit.log({
        userId: user.id,
        tenantId: user.tenant_id ?? undefined,
        action: AuditAction.SSO_LOGIN_FAILED,
        module: AuditModule.SSO,
      });
      throw new ForbiddenException({ code: 'ACCOUNT_INACTIVE', message: 'Account is inactive or suspended.' });
    }

    await this.prisma.user.update({
      where: { id: user.id },
      data: {
        sso_provider: config.provider,
        sso_provider_id: sub,
        last_login_at: new Date(),
      },
    });

    const { accessToken, refreshToken } = await this.auth.issueSessionAfterAuthentication(
      user.id,
      user.role,
      user.tenant_id,
      user.is_employee,
      ip,
      device,
    );

    await this.audit.log({
      userId: user.id,
      tenantId: user.tenant_id ?? undefined,
      action: AuditAction.SSO_LOGIN_SUCCESS,
      module: AuditModule.SSO,
      targetId: user.id,
      ipAddress: ip,
      device,
    });

    return { accessToken, refreshToken };
  }

  async handleWebhookDeactivation(dto: SsoWebhookDto, secretHeader: string | undefined): Promise<{ success: boolean }> {
    const expected = process.env.SSO_WEBHOOK_SECRET;
    if (!expected || secretHeader !== expected) {
      throw new UnauthorizedException({ code: 'INVALID_WEBHOOK_SECRET', message: 'Invalid webhook secret.' });
    }

    if (dto.event !== 'USER_DEACTIVATED' && dto.event !== 'USER_DELETED') {
      return { success: true };
    }

    const email = dto.email.trim().toLowerCase();
    const user = await this.prisma.user.findFirst({
      where: { email, is_deleted: false },
    });
    if (!user) {
      return { success: true };
    }

    await this.softDeleteAndNotify(user, 'WEBHOOK', dto.reason ?? null);

    await this.audit.log({
      action: AuditAction.ACCOUNT_DEACTIVATED_SSO,
      module: AuditModule.SSO,
      targetId: user.id,
      tenantId: user.tenant_id ?? undefined,
      metadata: { trigger: 'WEBHOOK', email },
    });

    return { success: true };
  }

  async deactivateUserFromIdpRejection(userId: string, tenantId: string, idpError: string): Promise<void> {
    const user = await this.prisma.user.findUnique({ where: { id: userId } });
    if (!user || user.is_deleted) return;

    await this.softDeleteAndNotify(user, 'LOGIN_REJECTED', idpError);

    await this.audit.log({
      action: AuditAction.ACCOUNT_DEACTIVATED_SSO,
      module: AuditModule.SSO,
      targetId: userId,
      tenantId,
      metadata: { trigger: 'LOGIN_REJECTED', idp_error: idpError },
    });
  }

  private async softDeleteAndNotify(
    user: User,
    trigger: 'LOGIN_REJECTED' | 'WEBHOOK',
    idpError: string | null,
  ): Promise<void> {
    await this.prisma.user.update({
      where: { id: user.id },
      data: {
        is_deleted: true,
        deleted_at: new Date(),
        is_active: false,
      },
    });

    await this.prisma.session.updateMany({
      where: { user_id: user.id, is_revoked: false },
      data: { is_revoked: true },
    });

    if (!user.tenant_id) {
      this.logger.warn(`SsoDeactivationEvent skipped: user ${user.id} has no tenant_id`);
      return;
    }

    const event = await this.prisma.ssoDeactivationEvent.create({
      data: {
        user_id: user.id,
        tenant_id: user.tenant_id,
        trigger,
        idp_error: idpError,
      },
    });

    await this.ssoNotification.notifyAdmins(
      { id: user.id, tenant_id: user.tenant_id, email: user.email },
      trigger,
      event.id,
    );
  }
}
