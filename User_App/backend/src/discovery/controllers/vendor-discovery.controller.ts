import { Controller, Get, UseGuards } from '@nestjs/common';
import { Role } from '@prisma/client';
import { DiscoveryService } from '../services/discovery.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';

@Controller('vendor/discovery')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorDiscoveryController {
  constructor(private readonly discovery: DiscoveryService) {}

  @Get('promotions')
  getPromotions(@CurrentUser() user: JwtPayload) {
    return this.discovery.getVendorPromotions(user.sub);
  }
}
