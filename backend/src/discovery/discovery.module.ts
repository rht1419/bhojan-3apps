import { Module } from '@nestjs/common';
import {
  DiscoveryController,
  SiteVendorController,
} from './controllers/discovery.controller.js';
import { DiscoveryService } from './services/discovery.service.js';

@Module({
  controllers: [DiscoveryController, SiteVendorController],
  providers: [DiscoveryService],
  exports: [DiscoveryService],
})
export class DiscoveryModule {}
