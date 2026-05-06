import { Controller, Get, Post, Delete, Body, Param, Query } from '@nestjs/common';
import { VendorHolidaysService } from './vendor-holidays.service.js';

// EP-141 POST   /vendor/holidays
// EP-142 GET    /vendor/holidays
//        DELETE /vendor/holidays/:id  (unnumbered)

@Controller('vendor/holidays')
export class VendorHolidaysController {
  constructor(private readonly vendorHolidaysService: VendorHolidaysService) {}

  @Post()
  createHoliday(@Body() dto: any) {
    return this.vendorHolidaysService.createHoliday(dto);
  }

  @Get()
  listHolidays(@Query('from') from?: string, @Query('to') to?: string) {
    return this.vendorHolidaysService.listHolidays(from, to);
  }

  @Delete(':id')
  deleteHoliday(@Param('id') id: string) {
    return this.vendorHolidaysService.deleteHoliday(id);
  }
}
