import { Module } from '@nestjs/common';
import { PrismaModule } from '../../prisma/prisma.module.js';
import { VendorHolidaysController } from './vendor-holidays.controller.js';
import { VendorHolidaysService } from './vendor-holidays.service.js';

@Module({
  imports: [PrismaModule],
  controllers: [VendorHolidaysController],
  providers: [VendorHolidaysService],
})
export class VendorHolidaysModule {}
