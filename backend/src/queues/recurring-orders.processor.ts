import { Processor, Process } from '@nestjs/bull';
import { InjectQueue } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import type { Queue } from 'bull';
import { RecurringFrequency } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service.js';
import { OrdersService } from '../orders/orders.service.js';

export interface RecurringOrdersJob {
  recurring_order_id: string;
}

function computeNextOrderAt(frequency: RecurringFrequency, from: Date): Date {
  const next = new Date(from);
  switch (frequency) {
    case 'DAILY':
      next.setDate(next.getDate() + 1);
      break;
    case 'WEEKDAYS':
      next.setDate(next.getDate() + 1);
      while (next.getDay() === 0 || next.getDay() === 6) next.setDate(next.getDate() + 1);
      break;
    case 'WEEKLY':
      next.setDate(next.getDate() + 7);
      break;
  }
  return next;
}

@Processor('recurring-orders')
export class RecurringOrdersProcessor {
  private readonly logger = new Logger(RecurringOrdersProcessor.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly ordersService: OrdersService,
    @InjectQueue('recurring-orders') private readonly recurringQueue: Queue,
  ) {}

  @Process()
  async handle(job: Job<RecurringOrdersJob>): Promise<void> {
    const id = job.data.recurring_order_id;
    try {
      const record = await this.prisma.recurringOrder.findUnique({
        where: { id },
        include: { vendor: true },
      });
      if (!record || !record.is_active) return;

      const openPause = await this.prisma.subscriptionPause.findFirst({
        where: { subscription_id: id, resumed_at: null },
        select: { id: true },
      });
      if (openPause) {
        const nextOrderAt = computeNextOrderAt(record.frequency, new Date());
        await this.prisma.recurringOrder.update({
          where: { id },
          data: { next_order_at: nextOrderAt },
        });
        await this.recurringQueue.add(
          { recurring_order_id: id },
          { delay: Math.max(0, nextOrderAt.getTime() - Date.now()), jobId: `recurring:${id}` },
        );
        return;
      }

      const startOfToday = new Date();
      startOfToday.setHours(0, 0, 0, 0);
      const endOfToday = new Date();
      endOfToday.setHours(23, 59, 59, 999);
      const holiday = await this.prisma.vendorHoliday.findFirst({
        where: {
          vendor_id: record.vendor_id,
          date: { gte: startOfToday, lte: endOfToday },
        },
        select: { id: true },
      });
      if (holiday) {
        const nextOrderAt = computeNextOrderAt(record.frequency, new Date());
        await this.prisma.recurringOrder.update({
          where: { id },
          data: { next_order_at: nextOrderAt },
        });
        await this.recurringQueue.add(
          { recurring_order_id: id },
          { delay: Math.max(0, nextOrderAt.getTime() - Date.now()), jobId: `recurring:${id}` },
        );
        return;
      }

      const snapshot = record.cart_snapshot as {
        items?: unknown[];
        notes?: unknown;
      };
      await this.ordersService.createOrder({
        user_id: record.user_id,
        vendor_id: record.vendor_id,
        tenant_id: record.tenant_id,
        cart_snapshot: record.cart_snapshot,
        recurring_order_id: record.id,
        delivery_type: record.delivery_type,
        delivery_address: record.delivery_address,
        slot_id: record.slot_id,
        items: snapshot?.items ?? [],
        notes: snapshot?.notes ?? null,
      });

      const nextOrderAt = computeNextOrderAt(record.frequency, new Date());
      await this.prisma.recurringOrder.update({
        where: { id },
        data: { next_order_at: nextOrderAt },
      });
      await this.recurringQueue.add(
        { recurring_order_id: id },
        { delay: Math.max(0, nextOrderAt.getTime() - Date.now()), jobId: `recurring:${id}` },
      );
    } catch (error) {
      this.logger.error(
        `Failed recurring materialisation for ${id}`,
        error instanceof Error ? error.stack : undefined,
      );
    }
  }
}
