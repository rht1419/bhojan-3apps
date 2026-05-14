import { Module } from '@nestjs/common';
import { BullModule } from '@nestjs/bull';
import { PrismaModule } from '../../prisma/prisma.module.js';
import { NotificationsModule } from '../../notifications/notifications.module.js';
import { VendorSubscriptionsController } from './vendor-subscriptions.controller.js';
import { VendorSubscriptionsService } from './vendor-subscriptions.service.js';

@Module({
  imports: [
    PrismaModule,
    NotificationsModule,
    BullModule.registerQueue({ name: 'recurring-orders' }),
  ],
  controllers: [VendorSubscriptionsController],
  providers: [VendorSubscriptionsService],
})
export class VendorSubscriptionsModule {}
