import { Controller, Get, Post, Patch, Delete, Body, Param, UseGuards } from '@nestjs/common';
import { VendorNotificationsService } from './vendor-notifications.service.js';
import { RegisterDeviceDto } from '../dto/register-device.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('vendor/notifications')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorNotificationsController {
  constructor(private readonly vendorNotificationsService: VendorNotificationsService) {}

  // EP-148
  @Post('register-device')
  registerDevice(@CurrentUser() user: JwtPayload, @Body() dto: RegisterDeviceDto) {
    return this.vendorNotificationsService.registerDevice(user.sub, dto);
  }

  // Logout / role-switch cleanup.
  @Delete('register-device')
  unregisterDevice(
    @CurrentUser() user: JwtPayload,
    @Body() body: { fcm_token?: string },
  ) {
    return this.vendorNotificationsService.unregisterDevice(user.sub, body?.fcm_token ?? '');
  }

  @Get()
  listNotifications(@CurrentUser() user: JwtPayload) {
    return this.vendorNotificationsService.listNotifications(user.sub);
  }

  @Patch(':id/read')
  markRead(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.vendorNotificationsService.markRead(user.sub, id);
  }

  @Post('test')
  testPush(@CurrentUser() user: JwtPayload) {
    return this.vendorNotificationsService.testPush(user.sub);
  }
}
