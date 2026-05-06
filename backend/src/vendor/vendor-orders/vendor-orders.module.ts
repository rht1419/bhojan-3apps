import { Module } from '@nestjs/common';
import { VendorOrdersController } from './vendor-orders.controller.js';
import { VendorOrdersService } from './vendor-orders.service.js';
import { PrismaModule } from '../../prisma/prisma.module.js';
import { VendorGateway } from '../gateways/vendor.gateway.js';

@Module({
  imports: [PrismaModule],
  controllers: [VendorOrdersController],
  providers: [VendorOrdersService, VendorGateway],
  exports: [VendorOrdersService, VendorGateway],
})
export class VendorOrdersModule {}
