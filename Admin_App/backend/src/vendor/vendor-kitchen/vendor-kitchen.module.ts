import { Module } from '@nestjs/common';
import { PrismaModule } from '../../prisma/prisma.module.js';
import { VendorKitchenController } from './vendor-kitchen.controller.js';
import { VendorKitchenService } from './vendor-kitchen.service.js';

@Module({
  imports: [PrismaModule],
  controllers: [VendorKitchenController],
  providers: [VendorKitchenService],
  exports: [VendorKitchenService],
})
export class VendorKitchenModule {}
