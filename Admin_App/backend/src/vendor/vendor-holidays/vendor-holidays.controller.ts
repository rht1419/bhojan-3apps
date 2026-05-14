import { Controller, Get, Post, Delete, Body, Param, Query, UseGuards } from '@nestjs/common';
import { VendorHolidaysService } from './vendor-holidays.service.js';
import { CreateHolidayDto } from './dto/create-holiday.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('vendor/holidays')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorHolidaysController {
  constructor(private readonly vendorHolidaysService: VendorHolidaysService) {}

  // EP-141
  @Post()
  createHoliday(@CurrentUser() user: JwtPayload, @Body() dto: CreateHolidayDto) {
    return this.vendorHolidaysService.createHoliday(user.sub, dto);
  }

  // EP-142
  @Get()
  listHolidays(@CurrentUser() user: JwtPayload, @Query('from') from?: string, @Query('to') to?: string) {
    return this.vendorHolidaysService.listHolidays(user.sub, from, to);
  }

  @Delete(':id')
  deleteHoliday(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.vendorHolidaysService.deleteHoliday(user.sub, id);
  }
}
