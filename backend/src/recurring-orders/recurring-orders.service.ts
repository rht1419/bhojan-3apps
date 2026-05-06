import { Injectable } from '@nestjs/common';
import { InjectQueue } from '@nestjs/bull';
import type { Queue } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateRecurringOrderDto } from './dto/create-recurring-order.dto.js';
import { UpdateRecurringOrderDto } from './dto/update-recurring-order.dto.js';
import { PauseRecurringOrderDto } from './dto/pause-recurring-order.dto.js';
import { RecurringFrequency } from '@prisma/client';

function computeNextOrderAt(frequency: RecurringFrequency, from: Date): Date {
  const next = new Date(from);
  switch (frequency) {
    case 'DAILY':
      next.setDate(next.getDate() + 1);
      break;
    case 'WEEKDAYS':
      // Advance 1 day, then skip Saturday (6) and Sunday (0)
      next.setDate(next.getDate() + 1);
      while (next.getDay() === 0 || next.getDay() === 6) {
        next.setDate(next.getDate() + 1);
      }
      break;
    case 'WEEKLY':
      next.setDate(next.getDate() + 7);
      break;
  }
  return next;
}

@Injectable()
export class RecurringOrdersService {
  constructor(
    private readonly prisma: PrismaService,
    @InjectQueue('recurring-orders') private readonly recurringQueue: Queue,
  ) {}

  async create(dto: CreateRecurringOrderDto) {
    // TODO: EP-116 (Nandan)
    // 1. Validate vendor_profile_id + tenant_id + menu_item_ids exist
    // 2. Create RecurringOrder with status = ACTIVE
    // 3. Set next_order_at = computeNextOrderAt(frequency, start_date)
    // 4. Enqueue recurring-orders job delayed until next_order_at
  }

  async list() {
    // TODO: EP-117 (Nandan) — list RecurringOrders for authenticated user
  }

  async get(id: string) {
    // TODO: EP-118 (Nandan) — get single RecurringOrder, verify belongs to user
  }

  async update(id: string, dto: UpdateRecurringOrderDto) {
    // TODO: EP-119 (Nandan)
    // Allow updating: delivery_time_slot, items, notes
    // Recompute next_order_at if frequency changed, re-enqueue job
  }

  async cancel(id: string) {
    // TODO: EP-120 (Nandan)
    // Set status = CANCELLED, remove pending Bull job
  }

  async pause(id: string, dto: PauseRecurringOrderDto) {
    // TODO: EP-121 (Nandan)
    // Create SubscriptionPause record
    // Delay/remove Bull job until resume_at
    // Set RecurringOrder.paused_until
  }

  async resume(id: string) {
    // TODO: EP-122 (Nandan)
    // Close open SubscriptionPause (set actual_resume_at = now())
    // Recompute next_order_at = computeNextOrderAt(frequency, now)
    // Re-enqueue Bull job
  }
}
