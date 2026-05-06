import { Module } from '@nestjs/common';
import { PrismaModule } from '../prisma/prisma.module.js';
import { NotificationsController } from './notifications.controller.js';
import { NotificationsService } from './notifications.service.js';
import { FcmService } from './fcm.service.js';
import { VendorNotificationsController } from './vendor-notifications/vendor-notifications.controller.js';
import { VendorNotificationsService } from './vendor-notifications/vendor-notifications.service.js';

@Module({
  imports: [PrismaModule],
  controllers: [NotificationsController, VendorNotificationsController],
  providers: [NotificationsService, FcmService, VendorNotificationsService],
  exports: [FcmService, NotificationsService],
})
export class NotificationsModule {}
