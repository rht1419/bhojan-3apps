import { Module } from '@nestjs/common';
import {
  AdminTenantSitesController,
  TenantsController,
} from './tenants.controller.js';
import { TenantsService } from './services/tenants.service.js';

@Module({
  controllers: [TenantsController, AdminTenantSitesController],
  providers: [TenantsService],
  exports: [TenantsService],
})
export class TenantsModule {}
