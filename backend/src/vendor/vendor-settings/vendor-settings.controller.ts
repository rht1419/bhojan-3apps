import { Controller, Get, Patch, Body } from '@nestjs/common';
import { VendorSettingsService } from './vendor-settings.service.js';

// EP-133 GET   /vendor/kitchen/display-token
// EP-134 GET   /vendor/settings/order-limits
// EP-135 PATCH /vendor/settings/order-limits
// EP-136 PATCH /vendor/settings/capacity

@Controller('vendor/settings')
export class VendorSettingsController {
  constructor(private readonly vendorSettingsService: VendorSettingsService) {}

  @Get('order-limits')
  getOrderLimits() {
    return this.vendorSettingsService.getOrderLimits();
  }

  @Patch('order-limits')
  updateOrderLimits(@Body() dto: any) {
    return this.vendorSettingsService.updateOrderLimits(dto);
  }

  @Patch('capacity')
  updateCapacity(@Body() dto: any) {
    return this.vendorSettingsService.updateCapacity(dto);
  }
}
