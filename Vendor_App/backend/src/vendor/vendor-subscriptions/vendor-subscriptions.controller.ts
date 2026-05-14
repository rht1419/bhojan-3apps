import { Controller, Get, Patch, Body, Param, UseGuards } from '@nestjs/common';
import { Role } from '@prisma/client';
import { VendorSubscriptionsService } from './vendor-subscriptions.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';

// EP-138 GET   /vendor/subscriptions
// EP-139 PATCH /vendor/subscriptions/:id/pause
// EP-140 PATCH /vendor/subscriptions/:id/resume

@Controller('vendor/subscriptions')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorSubscriptionsController {
  constructor(private readonly vendorSubscriptionsService: VendorSubscriptionsService) {}

  @Get()
  listSubscriptions(@CurrentUser() user: JwtPayload) {
    return this.vendorSubscriptionsService.listSubscriptions(user.sub);
  }

  @Patch(':id/pause')
  pauseSubscription(
    @CurrentUser() user: JwtPayload,
    @Param('id') id: string,
    @Body() dto: { reason?: string },
  ) {
    return this.vendorSubscriptionsService.pauseSubscription(user.sub, id, dto);
  }

  @Patch(':id/resume')
  resumeSubscription(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.vendorSubscriptionsService.resumeSubscription(user.sub, id);
  }
}
