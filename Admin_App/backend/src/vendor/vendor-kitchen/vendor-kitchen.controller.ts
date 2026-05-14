import { Controller, Get, UseGuards } from '@nestjs/common';
import { VendorKitchenService } from './vendor-kitchen.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { Role } from '@prisma/client';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';

/**
 * EP-133  GET /vendor/kitchen/display-token
 *
 * Kitchen Display System (KDS) endpoints.
 * All routes are VENDOR-auth-only; no cross-vendor data exposure.
 *
 * Note on kitchen active queue:
 *   The KDS active queue (ACCEPTED + PREPARING + READY orders, oldest-first)
 *   is served by the existing  GET /vendor/orders?status=ACCEPTED,PREPARING,READY&sort=asc
 *   endpoint (EP-123).  No separate endpoint is required per the contract spec.
 */
@Controller('vendor/kitchen')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorKitchenController {
  constructor(private readonly vendorKitchenService: VendorKitchenService) {}

  // EP-133 ─────────────────────────────────────────────────────────────────
  /**
   * Retrieve (or generate) the read-only KDS display token.
   * If `display_mode_token` is null, generates a UUID and persists it.
   *
   * Response 200:
   *   { "display_token": "uuid", "kds_url": "/vendor/kitchen/kds?token=uuid" }
   */
  @Get('display-token')
  getDisplayToken(@CurrentUser() user: any) {
    return this.vendorKitchenService.getDisplayToken(user.id);
  }
}
