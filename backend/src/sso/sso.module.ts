import { Module } from '@nestjs/common';
import { SsoController } from './controllers/sso.controller.js';
import { AdminSsoController } from './controllers/admin-sso.controller.js';
import { SsoService } from './services/sso.service.js';
import { SsoConfigService } from './services/sso-config.service.js';
import { SsoNotificationService } from './services/sso-notification.service.js';
import { AuthModule } from '../auth/auth.module.js';
import { AuditModule } from '../audit/audit.module.js';
import { RedisModule } from '../redis/redis.module.js';
import { PrismaModule } from '../prisma/prisma.module.js';

@Module({
  imports: [AuthModule, AuditModule, RedisModule, PrismaModule],
  controllers: [SsoController, AdminSsoController],
  providers: [SsoService, SsoConfigService, SsoNotificationService],
  exports: [SsoService],
})
export class SsoModule {}
