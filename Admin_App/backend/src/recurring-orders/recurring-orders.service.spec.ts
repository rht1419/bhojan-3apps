import { BadRequestException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { RecurringOrdersService } from './recurring-orders.service';

describe('RecurringOrdersService', () => {
  const prisma = {
    vendorProfile: { findUnique: jest.fn() },
    vendorSettings: { findUnique: jest.fn() },
    menuItem: { findMany: jest.fn() },
    itemAddon: { findMany: jest.fn() },
    recurringOrder: { create: jest.fn(), findMany: jest.fn(), findUnique: jest.fn(), update: jest.fn() },
    subscriptionPause: { findFirst: jest.fn(), create: jest.fn(), update: jest.fn() },
  };
  const queue = { add: jest.fn(), getJob: jest.fn(), removeJobs: jest.fn() };

  const service = new RecurringOrdersService(prisma as never, queue as never);

  beforeEach(() => {
    jest.clearAllMocks();
  });

  const createDto = {
    vendor_profile_id: 'vp-1',
    tenant_id: 'tenant-1',
    items: [{ menu_item_id: 'item-1', quantity: 1 }],
    days: [1, 2],
    frequency: 'DAILY' as const,
    start_date: new Date().toISOString(),
    delivery_type: 'TAKEAWAY' as const,
  };

  it('create throws BadRequestException when vendor not found', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue(null);

    await expect(service.create('user-1', createDto as never)).rejects.toThrow(BadRequestException);
  });

  it('create throws BadRequestException when accepts_pre_orders = false', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({
      id: 'vp-1',
      tenant_mappings: [{ tenant_id: 'tenant-1' }],
    });
    prisma.vendorSettings.findUnique.mockResolvedValue({ vendor_id: 'vp-1', accepts_pre_orders: false });

    await expect(service.create('user-1', createDto as never)).rejects.toThrow(BadRequestException);
  });

  it('create creates RecurringOrder and enqueues Bull job on happy path', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({
      id: 'vp-1',
      tenant_mappings: [{ tenant_id: 'tenant-1' }],
    });
    prisma.vendorSettings.findUnique.mockResolvedValue({ vendor_id: 'vp-1', accepts_pre_orders: true });
    prisma.menuItem.findMany.mockResolvedValue([
      { id: 'item-1', name: 'Test Item', base_price: 10, variants: [] },
    ]);
    prisma.itemAddon.findMany.mockResolvedValue([]);
    prisma.recurringOrder.create.mockResolvedValue({
      id: 'ro-1',
      is_active: true,
      next_order_at: new Date('2026-05-08T00:00:00.000Z'),
    });

    const result = await service.create('user-1', createDto as never);

    expect(prisma.recurringOrder.create).toHaveBeenCalled();
    expect(queue.add).toHaveBeenCalledWith(
      'auto-place-order',
      { recurring_order_id: 'ro-1' },
      expect.objectContaining({ jobId: 'recurring:ro-1' }),
    );
    expect(result).toEqual(
      expect.objectContaining({ recurring_order_id: 'ro-1', is_active: true, next_order_at: expect.any(Date) }),
    );
  });

  it('list returns only records where user_id = userId', async () => {
    prisma.recurringOrder.findMany.mockResolvedValue([{ id: 'ro-1' }]);

    await service.list('user-1');

    expect(prisma.recurringOrder.findMany).toHaveBeenCalledWith(
      expect.objectContaining({ where: { user_id: 'user-1' } }),
    );
  });

  it('get throws NotFoundException when not found and ForbiddenException when wrong user', async () => {
    prisma.recurringOrder.findUnique.mockResolvedValueOnce(null);
    await expect(service.get('user-1', 'ro-1')).rejects.toThrow(NotFoundException);

    prisma.recurringOrder.findUnique.mockResolvedValueOnce({ id: 'ro-1', user_id: 'user-2', pauses: [] });
    await expect(service.get('user-1', 'ro-1')).rejects.toThrow(ForbiddenException);
  });

  it('cancel sets is_active false and removes Bull job', async () => {
    prisma.recurringOrder.findUnique.mockResolvedValue({ id: 'ro-1', user_id: 'user-1' });
    prisma.recurringOrder.update.mockResolvedValue({ id: 'ro-1', is_active: false });

    await expect(service.cancel('user-1', 'ro-1')).resolves.toEqual({ success: true });
    expect(prisma.recurringOrder.update).toHaveBeenCalledWith({ where: { id: 'ro-1' }, data: { is_active: false } });
    expect(queue.removeJobs).toHaveBeenCalledWith('recurring:ro-1');
  });

  it('pause throws if already paused and creates SubscriptionPause on happy path', async () => {
    prisma.recurringOrder.findUnique.mockResolvedValue({ id: 'ro-1', user_id: 'user-1', is_active: true });
    prisma.subscriptionPause.findFirst.mockResolvedValueOnce({ id: 'sp-1' });

    await expect(service.pause('user-1', 'ro-1', { reason: 'travel' })).rejects.toThrow(BadRequestException);

    prisma.subscriptionPause.findFirst.mockResolvedValueOnce(null);
    prisma.subscriptionPause.create.mockResolvedValue({ id: 'sp-2' });
    await expect(service.pause('user-1', 'ro-1', { reason: 'travel' })).resolves.toEqual({ success: true });
    expect(prisma.subscriptionPause.create).toHaveBeenCalledWith({
      data: { subscription_id: 'ro-1', paused_by_role: 'USER', reason: 'travel' },
    });
  });

  it('resume throws if not paused, closes pause, recomputes next_order_at, re-enqueues', async () => {
    prisma.recurringOrder.findUnique.mockResolvedValue({
      id: 'ro-1',
      user_id: 'user-1',
      frequency: 'DAILY',
    });
    prisma.subscriptionPause.findFirst.mockResolvedValueOnce(null);

    await expect(service.resume('user-1', 'ro-1')).rejects.toThrow(BadRequestException);

    prisma.subscriptionPause.findFirst.mockResolvedValueOnce({ id: 'sp-1' });
    prisma.subscriptionPause.update.mockResolvedValue({ id: 'sp-1' });
    prisma.recurringOrder.update.mockResolvedValue({ id: 'ro-1' });

    await expect(service.resume('user-1', 'ro-1')).resolves.toEqual({ success: true });
    expect(prisma.subscriptionPause.update).toHaveBeenCalledWith({
      where: { id: 'sp-1' },
      data: { resumed_at: expect.any(Date) },
    });
    expect(prisma.recurringOrder.update).toHaveBeenCalledWith({
      where: { id: 'ro-1' },
      data: { next_order_at: expect.any(Date) },
    });
    expect(queue.add).toHaveBeenCalledWith(
      'auto-place-order',
      { recurring_order_id: 'ro-1' },
      expect.objectContaining({ jobId: 'recurring:ro-1' }),
    );
  });
});
