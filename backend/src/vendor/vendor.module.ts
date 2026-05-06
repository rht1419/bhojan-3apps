import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { ConfigModule } from '@nestjs/config';
import { VendorController } from './controllers/vendor.controller.js';
import { VendorService } from './services/vendor.service.js';
import { AuthModule } from '../auth/auth.module.js';
import { AuditModule } from '../audit/audit.module.js';
import { OtpModule } from '../otp/otp.module.js';
import { VendorOrdersModule } from './vendor-orders/vendor-orders.module.js';
import { VendorSettingsModule } from './vendor-settings/vendor-settings.module.js';
import { VendorHolidaysModule } from './vendor-holidays/vendor-holidays.module.js';
import { VendorSubscriptionsModule } from './vendor-subscriptions/vendor-subscriptions.module.js';
import { VendorKitchenModule } from './vendor-kitchen/vendor-kitchen.module.js';

@Module({
  imports: [
    JwtModule.register({}),
    AuthModule,
    AuditModule,
    OtpModule,
    ConfigModule,
    VendorOrdersModule,
    VendorSettingsModule,
    VendorHolidaysModule,
    VendorSubscriptionsModule,
    VendorKitchenModule,
  ],
  controllers: [VendorController],
  providers: [VendorService],
})
export class VendorModule {}
