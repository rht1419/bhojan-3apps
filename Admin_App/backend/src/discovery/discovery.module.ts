import { Module } from '@nestjs/common';
import {
  DiscoveryController,
  SiteVendorController,
} from './controllers/discovery.controller.js';
import { VendorDiscoveryController } from './controllers/vendor-discovery.controller.js';
import { DiscoveryService } from './services/discovery.service.js';

@Module({
  controllers: [DiscoveryController, SiteVendorController, VendorDiscoveryController],
  providers: [DiscoveryService],
  exports: [DiscoveryService],
})
export class DiscoveryModule {}
