import { Module } from '@nestjs/common';
import { BullModule } from '@nestjs/bull';
import { AdminAuthController } from './controllers/admin-auth.controller.js';
import { AdminVendorController } from './controllers/admin-vendor.controller.js';
import { AdminEmployeeController } from './controllers/admin-employee.controller.js';
import { AdminDelegationController } from './controllers/admin-delegation.controller.js';
import { AdminDiscoveryController } from './controllers/admin-discovery.controller.js';
import { AdminDiscoveryAnalyticsController } from './controllers/admin-discovery-analytics.controller.js';
import { AdminDiscoveryRatingsController } from './controllers/admin-discovery-ratings.controller.js';
import { AdminAuthService } from './services/admin-auth.service.js';
import { AdminVendorService } from './services/admin-vendor.service.js';
import { AdminEmployeeService } from './services/admin-employee.service.js';
import { AdminDelegationService } from './services/admin-delegation.service.js';
import { AdminDiscoveryService } from './services/admin-discovery.service.js';
import { AdminDiscoveryAnalyticsService } from './services/admin-discovery-analytics.service.js';
import { AdminDiscoveryRatingsService } from './services/admin-discovery-ratings.service.js';
import { EmployeeBulkUploadProcessor } from './processors/employee-bulk-upload.processor.js';
import { AuditExportProcessor } from './processors/audit-export.processor.js';
import { AuthModule } from '../auth/auth.module.js';
import { AuditModule } from '../audit/audit.module.js';
import { OtpModule } from '../otp/otp.module.js';
import { AdminOrdersController } from './admin-orders/admin-orders.controller.js';
import { AdminOrdersService } from './admin-orders/admin-orders.service.js';
import { AdminBroadcastController } from './admin-broadcast/admin-broadcast.controller.js';
import { AdminBroadcastService } from './admin-broadcast/admin-broadcast.service.js';
import { AdminAnalyticsController } from './admin-analytics/admin-analytics.controller.js';
import { AdminAnalyticsService } from './admin-analytics/admin-analytics.service.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { RealtimeService } from '../common/services/realtime.service.js';
import { OrdersModule } from '../orders/orders.module.js';

@Module({
  imports: [
    AuthModule,
    AuditModule,
    OtpModule,
    PrismaModule,
    OrdersModule,
    BullModule.registerQueue(
      { name: 'employee-bulk-upload' },
      { name: 'audit-export' },
      { name: 'notification-fanout' },
      { name: 'refund-processing' },
    ),
  ],
  controllers: [
    AdminAuthController,
    AdminVendorController,
    AdminEmployeeController,
    AdminDelegationController,
    AdminDiscoveryController,
    AdminDiscoveryAnalyticsController,
    AdminDiscoveryRatingsController,
    AdminOrdersController,
    AdminBroadcastController,
    AdminAnalyticsController,
  ],
  providers: [
    AdminAuthService,
    AdminVendorService,
    AdminEmployeeService,
    AdminDelegationService,
    AdminDiscoveryService,
    AdminDiscoveryAnalyticsService,
    AdminDiscoveryRatingsService,
    EmployeeBulkUploadProcessor,
    AuditExportProcessor,
    AdminOrdersService,
    AdminBroadcastService,
    AdminAnalyticsService,
    RealtimeService,
  ],
})
export class AdminModule { }
