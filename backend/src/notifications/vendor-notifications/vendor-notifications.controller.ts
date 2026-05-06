import { Controller, Get, Post, Patch, Body, Param } from '@nestjs/common';
import { VendorNotificationsService } from './vendor-notifications.service.js';

// EP-148 POST  /vendor/notifications/register-device
// EP-149 GET   /vendor/notifications
// EP-150 PATCH /vendor/notifications/:id/read

@Controller('vendor/notifications')
export class VendorNotificationsController {
  constructor(private readonly vendorNotificationsService: VendorNotificationsService) {}

  @Post('register-device')
  registerDevice(@Body() dto: any) {
    return this.vendorNotificationsService.registerDevice(dto);
  }

  @Get()
  listNotifications() {
    return this.vendorNotificationsService.listNotifications();
  }

  @Patch(':id/read')
  markRead(@Param('id') id: string) {
    return this.vendorNotificationsService.markRead(id);
  }
}
