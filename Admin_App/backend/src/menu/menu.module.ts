import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { VendorMenuController } from './controllers/vendor-menu.controller.js';
import { VendorHoursController } from './controllers/vendor-hours.controller.js';
import { VendorMenuService } from './services/vendor-menu.service.js';
import { VendorHoursService } from './services/vendor-hours.service.js';
import { MenuRealtimeService } from './services/menu-realtime.service.js';
import { AuthModule } from '../auth/auth.module.js';
import { AuditModule } from '../audit/audit.module.js';
import { RedisModule } from '../redis/redis.module.js';

@Module({
  imports: [AuthModule, AuditModule, RedisModule, ConfigModule],
  controllers: [VendorMenuController, VendorHoursController],
  providers: [VendorMenuService, VendorHoursService, MenuRealtimeService],
  exports: [VendorMenuService],
})
export class MenuModule {}
