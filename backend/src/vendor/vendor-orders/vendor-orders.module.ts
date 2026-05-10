import { Module } from '@nestjs/common';
import { BullModule } from '@nestjs/bull';
import { JwtModule } from '@nestjs/jwt';
import { ConfigModule } from '@nestjs/config';
import { VendorOrdersController } from './vendor-orders.controller.js';
import { VendorOrdersService } from './vendor-orders.service.js';
import { PrismaModule } from '../../prisma/prisma.module.js';
import { VendorGateway } from '../gateways/vendor.gateway.js';
import { OrdersModule } from '../../orders/orders.module.js';

@Module({
  imports: [
    PrismaModule,
    OrdersModule,
    ConfigModule,
    JwtModule.register({}),
    BullModule.registerQueue({ name: 'order-status-change' }),
    BullModule.registerQueue({ name: 'refund-processing' }),
    BullModule.registerQueue({ name: 'vendor-auto-status' }),
  ],
  controllers: [VendorOrdersController],
  providers: [VendorOrdersService, VendorGateway],
  exports: [VendorOrdersService, VendorGateway],
})
export class VendorOrdersModule {}
