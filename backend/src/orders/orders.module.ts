import { Module } from '@nestjs/common';
import { BullModule } from '@nestjs/bull';
import { OrdersController } from './orders.controller.js';
import { OrdersService } from './orders.service.js';
import { OrdersGateway } from './gateways/orders.gateway.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { RatingsModule } from '../ratings/ratings.module.js';

@Module({
  imports: [
    PrismaModule,
    RatingsModule,
    BullModule.registerQueue(
      { name: 'order-dispatch' },
      { name: 'communication-email' },
      { name: 'refund-processing' },
    ),
  ],
  controllers: [OrdersController],
  providers: [OrdersService, OrdersGateway],
  exports: [OrdersService, OrdersGateway],
})
export class OrdersModule {}
