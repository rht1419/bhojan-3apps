import { Controller, Get, Put, Body, UseGuards } from '@nestjs/common';
import { VendorHoursService } from '../services/vendor-hours.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';
import { UpsertHoursDto } from '../dto/upsert-hours.dto.js';

@Controller('vendor/hours')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorHoursController {
  constructor(private readonly hoursService: VendorHoursService) {}

  // EP-102 — GET /vendor/hours
  @Get()
  getHours(@CurrentUser() user: JwtPayload) {
    return this.hoursService.getHours(user.sub);
  }

  // EP-103 — PUT /vendor/hours
  @Put()
  upsertHours(@CurrentUser() user: JwtPayload, @Body() dto: UpsertHoursDto) {
    return this.hoursService.upsertHours(user.sub, dto);
  }
}
