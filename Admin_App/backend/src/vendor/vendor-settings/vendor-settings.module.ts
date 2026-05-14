import { Module } from '@nestjs/common';
import { PrismaModule } from '../../prisma/prisma.module.js';
import { VendorSettingsController } from './vendor-settings.controller.js';
import { VendorSettingsService } from './vendor-settings.service.js';

@Module({
  imports: [PrismaModule],
  controllers: [VendorSettingsController],
  providers: [VendorSettingsService],
})
export class VendorSettingsModule {}
