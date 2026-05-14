import { Module, forwardRef } from '@nestjs/common';
import { BullModule } from '@nestjs/bull';
import { OrdersController } from './orders.controller.js';
import { OrdersService } from './orders.service.js';
import { OrdersGateway } from './gateways/orders.gateway.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { RatingsModule } from '../ratings/ratings.module.js';
import { JwtModule } from '@nestjs/jwt';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { VendorOrdersModule } from '../vendor/vendor-orders/vendor-orders.module.js';
import { RedisModule } from '../redis/redis.module.js';

@Module({
  imports: [
    PrismaModule,
    RatingsModule,
    RedisModule,
    forwardRef(() => VendorOrdersModule),
    JwtModule.registerAsync({
      imports: [ConfigModule],
      inject: [ConfigService],
      useFactory: async (configService: ConfigService) => ({
        secret: configService.get<string>('JWT_SECRET'),
      }),
    }),
    BullModule.registerQueue(
      { name: 'order-dispatch' },
      { name: 'communication-email' },
      { name: 'refund-processing' },
      { name: 'vendor-auto-status' },
    ),
  ],
  controllers: [OrdersController],
  providers: [OrdersService, OrdersGateway],
  exports: [OrdersService, OrdersGateway],
})
export class OrdersModule {}
