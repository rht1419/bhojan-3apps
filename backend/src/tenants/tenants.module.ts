import { Module } from '@nestjs/common';
import {
  AdminTenantsController,
  TenantsController,
} from './tenants.controller.js';
import { TenantsService } from './services/tenants.service.js';

@Module({
  controllers: [TenantsController, AdminTenantsController],
  providers: [TenantsService],
  exports: [TenantsService],
})
export class TenantsModule {}
