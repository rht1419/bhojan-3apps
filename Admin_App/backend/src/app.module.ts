import { Module, MiddlewareConsumer } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { BullModule } from '@nestjs/bull';
import { ScheduleModule } from '@nestjs/schedule';
import { PrismaModule } from './prisma/prisma.module.js';
import { RedisModule } from './redis/redis.module.js';
import { AuthModule } from './auth/auth.module.js';
import { TenantsModule } from './tenants/tenants.module.js';
import { AuditModule } from './audit/audit.module.js';
import { OtpModule } from './otp/otp.module.js';
import { VendorModule } from './vendor/vendor.module.js';
import { AdminModule } from './admin/admin.module.js';
import { MenuModule } from './menu/menu.module.js';
import { DiscoveryModule } from './discovery/discovery.module.js';
import { TenantMiddleware } from './tenants/middleware/tenant.middleware.js';
import { JwtModule } from '@nestjs/jwt';
import { FavouritesModule } from './favourites/favourites.module.js';
import { RatingsModule } from './ratings/ratings.module.js';
import { SsoModule } from './sso/sso.module.js';
import { CartModule } from './cart/cart.module.js';
import { OrdersModule } from './orders/orders.module.js';
import { NotificationsModule } from './notifications/notifications.module.js';
import { RecurringOrdersModule } from './recurring-orders/recurring-orders.module.js';
import { QueuesModule } from './queues/queues.module.js';

const redisUrl = process.env.REDIS_URL ?? 'redis://localhost:6379';
const parsedRedisUrl = new URL(redisUrl);
const redisHost = parsedRedisUrl.hostname || 'localhost';
const redisPort = Number(parsedRedisUrl.port || 6379);
const redisPassword = parsedRedisUrl.password || undefined;

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    JwtModule.register({ global: true }),
    // Bull queue — Redis-backed background job processing (bulk upload, audit export)
    BullModule.forRoot({
      redis: {
        host: redisHost,
        port: redisPort,
        password: redisPassword,
      },
    }),
    // Schedule module — enables @Cron decorators (delegation auto-revoke every 5 min)
    ScheduleModule.forRoot(),
    PrismaModule,
    RedisModule,
    OtpModule,
    AuditModule,
    AuthModule,
    TenantsModule,
    VendorModule,
    AdminModule,
    MenuModule,
    DiscoveryModule,
    FavouritesModule,
    RatingsModule,
    SsoModule,
    CartModule,
    OrdersModule,
    NotificationsModule,
    RecurringOrdersModule,
    QueuesModule,
  ],
})
export class AppModule {
  configure(consumer: MiddlewareConsumer) {
    consumer.apply(TenantMiddleware).forRoutes('*');
  }
}
