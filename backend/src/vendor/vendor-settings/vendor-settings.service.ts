import { Injectable, NotFoundException } from '@nestjs/common';
import type { Prisma } from '@prisma/client';
import { PrismaService } from '../../prisma/prisma.service.js';
import { UpdateOrderLimitsDto } from './dto/update-order-limits.dto.js';
import { UpdateCapacityDto } from './dto/update-capacity.dto.js';
import { UpdateVendorNotificationPrefDto } from './dto/update-vendor-notification-pref.dto.js';

@Injectable()
export class VendorSettingsService {
  constructor(private readonly prisma: PrismaService) {}

  private async resolveVendor(userId: string) {
    const vendor = await this.prisma.vendorProfile.findUnique({ where: { user_id: userId } });
    if (!vendor) throw new NotFoundException({ code: 'VENDOR_NOT_FOUND', message: 'Vendor profile not found.' });
    return vendor;
  }

  async getOrderLimits(userId: string) {
    const vendor = await this.resolveVendor(userId);
    const settings = await this.prisma.vendorSettings.findUnique({ where: { vendor_id: vendor.id } });
    const orderLimits = (settings?.order_limits as Record<string, unknown> | null) ?? null;
    return {
      order_limits: orderLimits,
      accepts_bulk: settings?.accepts_bulk ?? false,
      max_bulk_qty_per_item: settings?.max_bulk_qty_per_item ?? 20,
      batch_mode_enabled: settings?.batch_mode_enabled ?? false,
      accepts_pre_orders: settings?.accepts_pre_orders ?? false,
      is_accepting_orders: vendor.accepts_orders ?? true,
      pause_until: orderLimits?.pause_until ?? null,
    };
  }

  async updateOrderLimits(userId: string, dto: UpdateOrderLimitsDto) {
    const vendor = await this.resolveVendor(userId);
    const currentSettings = await this.prisma.vendorSettings.findUnique({ where: { vendor_id: vendor.id } });
    const data: Record<string, unknown> = {};
    const currentOrderLimits = (currentSettings?.order_limits as Record<string, unknown> | null) ?? {};
    const orderLimits: Record<string, unknown> = { ...currentOrderLimits };

    if (dto.order_limits !== undefined) {
      Object.assign(orderLimits, JSON.parse(dto.order_limits));
    }
    if (dto.max_orders_per_hour !== undefined) {
      orderLimits.max_orders_per_hour = dto.max_orders_per_hour;
      orderLimits.max_per_hour = dto.max_orders_per_hour;
    }
    if (dto.max_parallel_preparing !== undefined) {
      orderLimits.max_parallel_preparing = dto.max_parallel_preparing;
      orderLimits.concurrent_max = dto.max_parallel_preparing;
    }
    if (dto.pause_until !== undefined) {
      orderLimits.pause_until = dto.pause_until;
    }

    if (Object.keys(orderLimits).length > 0) data.order_limits = orderLimits;
    if (dto.accepts_bulk !== undefined) data.accepts_bulk = dto.accepts_bulk;
    if (dto.max_bulk_qty_per_item !== undefined) data.max_bulk_qty_per_item = dto.max_bulk_qty_per_item;
    if (dto.batch_mode_enabled !== undefined) data.batch_mode_enabled = dto.batch_mode_enabled;
    if (dto.accepts_pre_orders !== undefined) data.accepts_pre_orders = dto.accepts_pre_orders;

    const acceptingOrders = dto.is_accepting_orders ?? undefined;
    if (acceptingOrders !== undefined) {
      await this.prisma.vendorProfile.update({
        where: { id: vendor.id },
        data: { accepts_orders: acceptingOrders },
      });
    }

    const settings = await this.prisma.vendorSettings.upsert({
      where: { vendor_id: vendor.id },
      create: { vendor_id: vendor.id, ...data },
      update: data,
    });
    return { success: true, settings };
  }

  async updateCapacity(userId: string, dto: UpdateCapacityDto) {
    const vendor = await this.resolveVendor(userId);
    const acceptsOrders = dto.is_accepting_orders ?? dto.accepts_orders;
    const settings = await this.prisma.vendorSettings.findUnique({ where: { vendor_id: vendor.id } });
    const currentOrderLimits = (settings?.order_limits as Record<string, unknown> | null) ?? {};
    const orderLimits = { ...currentOrderLimits };

    if (dto.pause_until !== undefined) {
      orderLimits.pause_until = dto.pause_until;
    }

    await this.prisma.vendorProfile.update({
      where: { id: vendor.id },
      data: { accepts_orders: acceptsOrders ?? vendor.accepts_orders },
    });

    if (Object.keys(orderLimits).length > 0) {
      await this.prisma.vendorSettings.upsert({
        where: { vendor_id: vendor.id },
        create: { vendor_id: vendor.id, order_limits: orderLimits as Prisma.InputJsonValue },
        update: { order_limits: orderLimits as Prisma.InputJsonValue },
      });
    }

    return { success: true, is_accepting_orders: acceptsOrders ?? vendor.accepts_orders, pause_until: orderLimits.pause_until ?? null };
  }

  async getNotificationPrefs(userId: string) {
    const vendor = await this.resolveVendor(userId);
    const prefs = await this.prisma.vendorNotificationPref.findUnique({ where: { vendor_id: vendor.id } });
    return (
      prefs ?? {
        push_enabled: true,
        sound_enabled: true,
        volume_level: 80,
        repeat_interval_seconds: 30,
        new_order: true,
        order_cancelled: true,
        order_ready: true,
        low_stock: false,
        daily_summary: false,
      }
    );
  }

  async updateNotificationPrefs(userId: string, dto: UpdateVendorNotificationPrefDto) {
    const vendor = await this.resolveVendor(userId);
    const patch = Object.fromEntries(
      Object.entries(dto).filter(([, v]) => v !== undefined),
    ) as Record<string, unknown>;
    const prefs = await this.prisma.vendorNotificationPref.upsert({
      where: { vendor_id: vendor.id },
      create: { vendor_id: vendor.id, ...patch },
      update: patch,
    });
    return prefs;
  }
}
