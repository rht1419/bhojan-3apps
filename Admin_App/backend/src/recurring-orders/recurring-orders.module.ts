import { Module } from '@nestjs/common';
import { BullModule } from '@nestjs/bull';
import { PrismaModule } from '../prisma/prisma.module.js';
import { RecurringOrdersController } from './recurring-orders.controller.js';
import { RecurringOrdersService } from './recurring-orders.service.js';

@Module({
  imports: [
    PrismaModule,
    BullModule.registerQueue({ name: 'recurring-orders' }),
  ],
  controllers: [RecurringOrdersController],
  providers: [RecurringOrdersService],
  exports: [RecurringOrdersService],
})
export class RecurringOrdersModule {}
