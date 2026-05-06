import { Controller, Get, Patch, Body, UseGuards } from '@nestjs/common';
import { VendorSettingsService } from './vendor-settings.service.js';
import { UpdateOrderLimitsDto } from './dto/update-order-limits.dto.js';
import { UpdateCapacityDto } from './dto/update-capacity.dto.js';
import { UpdateVendorNotificationPrefDto } from './dto/update-vendor-notification-pref.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('vendor/settings')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorSettingsController {
  constructor(private readonly vendorSettingsService: VendorSettingsService) {}

  // EP-134
  @Get('order-limits')
  getOrderLimits(@CurrentUser() user: JwtPayload) {
    return this.vendorSettingsService.getOrderLimits(user.sub);
  }

  // EP-135
  @Patch('order-limits')
  updateOrderLimits(@CurrentUser() user: JwtPayload, @Body() dto: UpdateOrderLimitsDto) {
    return this.vendorSettingsService.updateOrderLimits(user.sub, dto);
  }

  // EP-136
  @Patch('capacity')
  updateCapacity(@CurrentUser() user: JwtPayload, @Body() dto: UpdateCapacityDto) {
    return this.vendorSettingsService.updateCapacity(user.sub, dto);
  }

  // EP-149
  @Get('notifications')
  getNotificationPrefs(@CurrentUser() user: JwtPayload) {
    return this.vendorSettingsService.getNotificationPrefs(user.sub);
  }

  // EP-150
  @Patch('notifications')
  updateNotificationPrefs(@CurrentUser() user: JwtPayload, @Body() dto: UpdateVendorNotificationPrefDto) {
    return this.vendorSettingsService.updateNotificationPrefs(user.sub, dto);
  }
}
