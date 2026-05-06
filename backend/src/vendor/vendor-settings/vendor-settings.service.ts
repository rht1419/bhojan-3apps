import { Injectable, NotFoundException } from '@nestjs/common';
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
    return {
      order_limits: settings?.order_limits ?? null,
      accepts_bulk: settings?.accepts_bulk ?? false,
      max_bulk_qty_per_item: settings?.max_bulk_qty_per_item ?? 20,
      batch_mode_enabled: settings?.batch_mode_enabled ?? false,
      accepts_pre_orders: settings?.accepts_pre_orders ?? false,
    };
  }

  async updateOrderLimits(userId: string, dto: UpdateOrderLimitsDto) {
    const vendor = await this.resolveVendor(userId);
    const data: Record<string, unknown> = {};
    if (dto.order_limits !== undefined) data.order_limits = JSON.parse(dto.order_limits);
    if (dto.accepts_bulk !== undefined) data.accepts_bulk = dto.accepts_bulk;
    if (dto.max_bulk_qty_per_item !== undefined) data.max_bulk_qty_per_item = dto.max_bulk_qty_per_item;
    if (dto.batch_mode_enabled !== undefined) data.batch_mode_enabled = dto.batch_mode_enabled;
    if (dto.accepts_pre_orders !== undefined) data.accepts_pre_orders = dto.accepts_pre_orders;

    const settings = await this.prisma.vendorSettings.upsert({
      where: { vendor_id: vendor.id },
      create: { vendor_id: vendor.id, ...data },
      update: data,
    });
    return { success: true, settings };
  }

  async updateCapacity(userId: string, dto: UpdateCapacityDto) {
    const vendor = await this.resolveVendor(userId);
    await this.prisma.vendorProfile.update({
      where: { id: vendor.id },
      data: { accepts_orders: dto.accepts_orders },
    });
    return { success: true, accepts_orders: dto.accepts_orders };
  }

  async getNotificationPrefs(userId: string) {
    const vendor = await this.resolveVendor(userId);
    const prefs = await this.prisma.vendorNotificationPref.findUnique({ where: { vendor_id: vendor.id } });
    return prefs ?? {
      sound_enabled: true, volume_level: 80, repeat_interval_seconds: 30,
      new_order: true, order_cancelled: true, order_ready: true, low_stock: false, daily_summary: false,
    };
  }

  async updateNotificationPrefs(userId: string, dto: UpdateVendorNotificationPrefDto) {
    const vendor = await this.resolveVendor(userId);
    const prefs = await this.prisma.vendorNotificationPref.upsert({
      where: { vendor_id: vendor.id },
      create: { vendor_id: vendor.id, ...dto },
      update: dto,
    });
    return prefs;
  }
}
