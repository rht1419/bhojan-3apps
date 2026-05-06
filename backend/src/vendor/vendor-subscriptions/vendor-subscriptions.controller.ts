import { Controller, Get, Patch, Body, Param } from '@nestjs/common';
import { VendorSubscriptionsService } from './vendor-subscriptions.service.js';

// EP-138 GET   /vendor/subscriptions
// EP-139 PATCH /vendor/subscriptions/:id/pause
// EP-140 PATCH /vendor/subscriptions/:id/resume

@Controller('vendor/subscriptions')
export class VendorSubscriptionsController {
  constructor(private readonly vendorSubscriptionsService: VendorSubscriptionsService) {}

  @Get()
  listSubscriptions() {
    return this.vendorSubscriptionsService.listSubscriptions();
  }

  @Patch(':id/pause')
  pauseSubscription(@Param('id') id: string, @Body() dto: any) {
    return this.vendorSubscriptionsService.pauseSubscription(id, dto);
  }

  @Patch(':id/resume')
  resumeSubscription(@Param('id') id: string) {
    return this.vendorSubscriptionsService.resumeSubscription(id);
  }
}
