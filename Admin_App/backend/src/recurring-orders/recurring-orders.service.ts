import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectQueue } from '@nestjs/bull';
import type { Queue } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateRecurringOrderDto } from './dto/create-recurring-order.dto.js';
import { UpdateRecurringOrderDto } from './dto/update-recurring-order.dto.js';
import { PauseRecurringOrderDto } from './dto/pause-recurring-order.dto.js';
import { Prisma, RecurringFrequency } from '@prisma/client';
import {
  resolveRecurringSnapshotLines,
  toPersistedSnapshotItems,
} from './recurring-snapshot-lines.js';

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

/** Next run strictly after `now`, preserving time-of-day from anchor. */
function nextOccurrenceAfterNow(frequency: RecurringFrequency, anchor: Date): Date {
  let next = anchor.getTime() > Date.now() ? new Date(anchor) : computeNextOrderAt(frequency, anchor);
  for (let i = 0; i < 370 && next.getTime() <= Date.now(); i++) {
    next = computeNextOrderAt(frequency, next);
  }
  return next;
}

@Injectable()
export class RecurringOrdersService {
  constructor(
    private readonly prisma: PrismaService,
    @InjectQueue('recurring-orders') private readonly recurringQueue: Queue,
  ) {}

  async create(userId: string, dto: CreateRecurringOrderDto) {
    const vendor = await this.prisma.vendorProfile.findUnique({
      where: { id: dto.vendor_profile_id },
      select: { id: true, tenant_mappings: { select: { tenant_id: true }, take: 1 } },
    });
    if (!vendor) {
      throw new BadRequestException({
        code: 'VENDOR_NOT_FOUND',
        message: 'Vendor not found.',
      });
    }
    const settings = await this.prisma.vendorSettings.findUnique({
      where: { vendor_id: vendor.id },
      select: { accepts_pre_orders: true },
    });
    if (settings !== null && settings.accepts_pre_orders === false) {
      throw new BadRequestException({
        code: 'PRE_ORDERS_DISABLED',
        message: 'Vendor does not accept scheduled or recurring orders.',
      });
    }

    const tenantId = vendor.tenant_mappings[0]?.tenant_id ?? dto.tenant_id;
    const anchor = dto.first_run_at
      ? new Date(dto.first_run_at)
      : new Date(dto.start_date);
    const nextOrderAt = dto.first_run_at
      ? nextOccurrenceAfterNow(dto.frequency, anchor)
      : computeNextOrderAt(dto.frequency, anchor);

    const deliveryAddress = dto.delivery_address
      ? JSON.stringify(dto.delivery_address)
      : undefined;

    const resolvedLines = await resolveRecurringSnapshotLines(
      this.prisma,
      vendor.id,
      dto.items as unknown[],
    );
    if (resolvedLines.length === 0) {
      throw new BadRequestException({
        code: 'RECURRING_NO_ITEMS',
        message: 'Add at least one valid menu item to this recurring order.',
      });
    }
    if (resolvedLines.length !== dto.items.length) {
      throw new BadRequestException({
        code: 'RECURRING_ITEM_INVALID',
        message: 'One or more menu items are invalid, unavailable, or do not belong to this vendor.',
      });
    }

    const record = await this.prisma.recurringOrder.create({
      data: {
        user_id: userId,
        vendor_id: vendor.id,
        tenant_id: tenantId,
        slot_id: dto.delivery_time_slot,
        frequency: dto.frequency,
        days: dto.days,
        cart_snapshot: {
          items: toPersistedSnapshotItems(resolvedLines),
          notes: dto.notes ?? null,
        } as Prisma.InputJsonValue,
        delivery_type: dto.delivery_type,
        delivery_address: deliveryAddress,
        start_date: new Date(dto.start_date),
        is_active: true,
        next_order_at: nextOrderAt,
      },
    });

    await this.recurringQueue.add(
      'auto-place-order',
      { recurring_order_id: record.id },
      { delay: Math.max(0, nextOrderAt.getTime() - Date.now()), jobId: `recurring:${record.id}` },
    );
    return {
      recurring_order_id: record.id,
      is_active: record.is_active,
      next_order_at: record.next_order_at,
    };
  }

  async list(userId: string) {
    return this.prisma.recurringOrder.findMany({
      where: { user_id: userId },
      include: {
        vendor: { select: { id: true, business_name: true } },
        pauses: { where: { resumed_at: null } },
      },
      orderBy: { created_at: 'desc' },
    });
  }

  async get(userId: string, id: string) {
    const record = await this.prisma.recurringOrder.findUnique({
      where: { id },
      include: {
        vendor: { select: { id: true, business_name: true } },
        pauses: true,
      },
    });
    if (!record) {
      throw new NotFoundException({
        code: 'RECURRING_ORDER_NOT_FOUND',
        message: 'Recurring order not found.',
      });
    }
    if (record.user_id !== userId) {
      throw new ForbiddenException({
        code: 'FORBIDDEN',
        message: 'You are not allowed to access this recurring order.',
      });
    }
    return record;
  }

  async update(userId: string, id: string, dto: UpdateRecurringOrderDto) {
    const existing = await this.prisma.recurringOrder.findUnique({ where: { id } });
    if (!existing) {
      throw new NotFoundException({
        code: 'RECURRING_ORDER_NOT_FOUND',
        message: 'Recurring order not found.',
      });
    }
    if (existing.user_id !== userId) {
      throw new ForbiddenException({
        code: 'FORBIDDEN',
        message: 'You are not allowed to update this recurring order.',
      });
    }

    const nextOrderAt =
      dto.frequency && dto.frequency !== existing.frequency
        ? computeNextOrderAt(dto.frequency, new Date())
        : existing.next_order_at;

    const existingSnapshot = existing.cart_snapshot as { items?: unknown; notes?: unknown } | null;
    const updated = await this.prisma.recurringOrder.update({
      where: { id },
      data: {
        ...(dto.frequency !== undefined && { frequency: dto.frequency }),
        ...(dto.days !== undefined && { days: dto.days }),
        ...(dto.delivery_time_slot !== undefined && { slot_id: dto.delivery_time_slot }),
        ...(dto.start_date !== undefined && { start_date: new Date(dto.start_date) }),
        ...(dto.delivery_address !== undefined && {
          delivery_address: dto.delivery_address ? JSON.stringify(dto.delivery_address) : null,
        }),
        ...(dto.items !== undefined || dto.notes !== undefined
          ? {
              cart_snapshot: {
                items: dto.items ?? existingSnapshot?.items ?? [],
                notes: dto.notes ?? existingSnapshot?.notes ?? null,
              },
            }
          : {}),
        ...(nextOrderAt !== undefined && { next_order_at: nextOrderAt }),
      },
    });

    if (dto.frequency && dto.frequency !== existing.frequency && nextOrderAt) {
      await this.recurringQueue.removeJobs(`recurring:${id}`);
      await this.recurringQueue.add(
        'auto-place-order',
        { recurring_order_id: id },
        { delay: Math.max(0, nextOrderAt.getTime() - Date.now()), jobId: `recurring:${id}` },
      );
    }
    return updated;
  }

  async cancel(userId: string, id: string) {
    const record = await this.prisma.recurringOrder.findUnique({ where: { id } });
    if (!record) {
      throw new NotFoundException({
        code: 'RECURRING_ORDER_NOT_FOUND',
        message: 'Recurring order not found.',
      });
    }
    if (record.user_id !== userId) {
      throw new ForbiddenException({
        code: 'FORBIDDEN',
        message: 'You are not allowed to cancel this recurring order.',
      });
    }
    await this.prisma.recurringOrder.update({ where: { id }, data: { is_active: false } });
    await this.recurringQueue.removeJobs(`recurring:${id}`);
    return { success: true };
  }

  async pause(userId: string, id: string, dto: PauseRecurringOrderDto) {
    const record = await this.prisma.recurringOrder.findUnique({ where: { id } });
    if (!record) {
      throw new NotFoundException({
        code: 'RECURRING_ORDER_NOT_FOUND',
        message: 'Recurring order not found.',
      });
    }
    if (record.user_id !== userId) {
      throw new ForbiddenException({
        code: 'FORBIDDEN',
        message: 'You are not allowed to pause this recurring order.',
      });
    }
    if (!record.is_active) {
      throw new BadRequestException({
        code: 'RECURRING_ORDER_INACTIVE',
        message: 'Cannot pause an inactive recurring order.',
      });
    }

    const openPause = await this.prisma.subscriptionPause.findFirst({
      where: { subscription_id: id, resumed_at: null },
      select: { id: true },
    });
    if (openPause) {
      throw new BadRequestException({
        code: 'RECURRING_ORDER_ALREADY_PAUSED',
        message: 'Recurring order is already paused.',
      });
    }

    await this.prisma.subscriptionPause.create({
      data: {
        subscription_id: id,
        paused_by_role: 'USER',
        reason: dto.reason,
      },
    });

    await this.recurringQueue.removeJobs(`recurring:${id}`);
    if (dto.resume_at) {
      await this.prisma.recurringOrder.update({
        where: { id },
        data: { next_order_at: new Date(dto.resume_at) },
      });
    }
    return { success: true };
  }

  async resume(userId: string, id: string) {
    const record = await this.prisma.recurringOrder.findUnique({ where: { id } });
    if (!record) {
      throw new NotFoundException({
        code: 'RECURRING_ORDER_NOT_FOUND',
        message: 'Recurring order not found.',
      });
    }
    if (record.user_id !== userId) {
      throw new ForbiddenException({
        code: 'FORBIDDEN',
        message: 'You are not allowed to resume this recurring order.',
      });
    }

    const openPause = await this.prisma.subscriptionPause.findFirst({
      where: { subscription_id: id, resumed_at: null },
      select: { id: true },
    });
    if (!openPause) {
      throw new BadRequestException({
        code: 'NO_OPEN_PAUSE',
        message: 'No active pause found for this recurring order.',
      });
    }

    await this.prisma.subscriptionPause.update({
      where: { id: openPause.id },
      data: { resumed_at: new Date() },
    });

    const base = record.next_order_at ?? new Date();
    const nextOrderAt = nextOccurrenceAfterNow(record.frequency, base);
    await this.prisma.recurringOrder.update({
      where: { id },
      data: { next_order_at: nextOrderAt },
    });
    await this.recurringQueue.add(
      'auto-place-order',
      { recurring_order_id: id },
      { delay: Math.max(0, nextOrderAt.getTime() - Date.now()), jobId: `recurring:${id}` },
    );
    return { success: true };
  }
}
