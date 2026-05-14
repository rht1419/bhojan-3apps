import { Injectable } from '@nestjs/common';
import { AuditAction, AuditModule, Role, type User } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import { AuditService } from '../../audit/services/audit.service.js';

@Injectable()
export class SsoNotificationService {
  constructor(
    private prisma: PrismaService,
    private audit: AuditService,
  ) {}

  async notifyAdmins(
    user: Pick<User, 'id' | 'tenant_id' | 'email'>,
    trigger: 'LOGIN_REJECTED' | 'WEBHOOK',
    deactivationEventId: string,
  ): Promise<void> {
    if (!user.tenant_id) return;

    const admins = await this.prisma.user.findMany({
      where: {
        tenant_id: user.tenant_id,
        role: Role.SUPER_ADMIN,
        is_active: true,
        is_deleted: false,
      },
      select: { id: true },
    });

    for (const admin of admins) {
      await this.audit.log({
        userId: admin.id,
        tenantId: user.tenant_id,
        action: AuditAction.ACCOUNT_DEACTIVATED_SSO,
        module: AuditModule.SSO,
        targetId: user.id,
        metadata: {
          deactivated_user_id: user.id,
          deactivated_email: user.email,
          trigger,
        },
      });
    }

    await this.prisma.ssoDeactivationEvent.update({
      where: { id: deactivationEventId },
      data: { notified_admins: true },
    });
  }
}
