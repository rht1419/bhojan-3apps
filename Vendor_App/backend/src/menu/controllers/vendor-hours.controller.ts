import { Controller, Get, Put, Post, Patch, Delete, Body, Param, UseGuards, HttpCode, HttpStatus } from '@nestjs/common';
import { VendorHoursService } from '../services/vendor-hours.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';
import { UpsertHoursDto } from '../dto/upsert-hours.dto.js';
import { CreateSlotDto } from '../dto/create-slot.dto.js';
import { UpdateSlotDto } from '../dto/update-slot.dto.js';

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

  // GET /vendor/hours/slots
  @Get('slots')
  getSlots(@CurrentUser() user: JwtPayload) {
    return this.hoursService.getSlots(user.sub);
  }

  // POST /vendor/hours/slots
  @Post('slots')
  @HttpCode(HttpStatus.CREATED)
  createSlot(@CurrentUser() user: JwtPayload, @Body() dto: CreateSlotDto) {
    return this.hoursService.createSlot(user.sub, dto);
  }

  // PATCH /vendor/hours/slots/:id
  @Patch('slots/:id')
  updateSlot(@CurrentUser() user: JwtPayload, @Param('id') slotId: string, @Body() dto: UpdateSlotDto) {
    return this.hoursService.updateSlot(user.sub, slotId, dto);
  }

  // DELETE /vendor/hours/slots/:id
  @Delete('slots/:id')
  @HttpCode(HttpStatus.OK)
  deleteSlot(@CurrentUser() user: JwtPayload, @Param('id') slotId: string) {
    return this.hoursService.deleteSlot(user.sub, slotId);
  }
}
