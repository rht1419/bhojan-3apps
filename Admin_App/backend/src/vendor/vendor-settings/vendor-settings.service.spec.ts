import { NotFoundException } from '@nestjs/common';
import { VendorSettingsService } from './vendor-settings.service';

describe('VendorSettingsService', () => {
  const prisma = {
    vendorProfile: { findUnique: jest.fn(), update: jest.fn() },
    vendorSettings: { findUnique: jest.fn(), upsert: jest.fn() },
    vendorNotificationPref: { findUnique: jest.fn(), upsert: jest.fn() },
    order: { count: jest.fn() },
  };

  const service = new VendorSettingsService(prisma as never);

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('getOrderLimits returns defaults when no VendorSettings row exists', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorSettings.findUnique.mockResolvedValue(null);

    await expect(service.getOrderLimits('user-1')).resolves.toEqual({
      order_limits: null,
      accepts_bulk: false,
      max_bulk_qty_per_item: 20,
      batch_mode_enabled: false,
      accepts_pre_orders: false,
      is_accepting_orders: true,
      pause_until: null,
    });
  });

  it('getOrderLimits throws NotFoundException when vendor not found', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue(null);

    await expect(service.getOrderLimits('user-1')).rejects.toThrow(NotFoundException);
  });

  it('updateOrderLimits accepts flattened order limit fields', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorSettings.upsert.mockResolvedValue({ id: 'vs-1' });

    await service.updateOrderLimits('user-1', {
      max_orders_per_hour: 50,
      max_parallel_preparing: 30,
      accepts_bulk: true,
    });

    expect(prisma.vendorSettings.upsert).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { vendor_id: 'vp-1' },
        create: expect.objectContaining({
          order_limits: {
            max_orders_per_hour: 50,
            max_per_hour: 50,
            max_parallel_preparing: 30,
            concurrent_max: 30,
          },
          accepts_bulk: true,
        }),
        update: expect.objectContaining({
          order_limits: {
            max_orders_per_hour: 50,
            max_per_hour: 50,
            max_parallel_preparing: 30,
            concurrent_max: 30,
          },
          accepts_bulk: true,
        }),
      }),
    );
  });

  it('updateCapacity calls vendorProfile.update with accepts_orders false', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorProfile.update.mockResolvedValue({ id: 'vp-1', accepts_orders: false });

    await service.updateCapacity('user-1', { accepts_orders: false });

    expect(prisma.vendorProfile.update).toHaveBeenCalledWith({
      where: { id: 'vp-1' },
      data: { accepts_orders: false },
    });
  });

  it('getNotificationPrefs returns defaults when no VendorNotificationPref row exists', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorNotificationPref.findUnique.mockResolvedValue(null);

    await expect(service.getNotificationPrefs('user-1')).resolves.toEqual({
      sound_enabled: true,
      volume_level: 80,
      repeat_interval_seconds: 30,
      new_order: true,
      order_cancelled: true,
      order_ready: true,
      low_stock: false,
      daily_summary: false,
      push_enabled: true,
    });
  });

  it('updateNotificationPrefs calls vendorNotificationPref.upsert with correct vendor_id', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorNotificationPref.upsert.mockResolvedValue({ id: 'vnp-1' });

    await service.updateNotificationPrefs('user-1', { new_order: false });

    expect(prisma.vendorNotificationPref.upsert).toHaveBeenCalledWith({
      where: { vendor_id: 'vp-1' },
      create: { vendor_id: 'vp-1', new_order: false },
      update: { new_order: false },
    });
  });
});
