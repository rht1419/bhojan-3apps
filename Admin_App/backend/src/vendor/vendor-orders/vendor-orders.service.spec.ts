import { VendorOrdersService } from './vendor-orders.service.js';

describe('VendorOrdersService', () => {
  const prisma = {
    vendorProfile: { findUnique: jest.fn() },
    order: { count: jest.fn() },
  };
  const redis = { get: jest.fn(), set: jest.fn() };
  const statusQueue = {};
  const refundQueue = {};
  const autoStatusQueue = { getJob: jest.fn(), remove: jest.fn() };
  const ordersGateway = {};
  const vendorGateway = {};
  const notificationsService = {};
  const fcmService = {};

  const service = new VendorOrdersService(
    prisma as never,
    redis as never,
    statusQueue as never,
    refundQueue as never,
    autoStatusQueue as never,
    ordersGateway as never,
    vendorGateway as never,
    notificationsService as never,
    fcmService as never,
  );

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('getCapacityCheck uses flattened order limit fields when present', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({
      id: 'vp-1',
      accepts_orders: true,
      settings: { order_limits: { max_parallel_preparing: 12 } },
    });
    prisma.order.count.mockResolvedValue(3);

    await expect(service.getCapacityCheck({ sub: 'user-1' } as never)).resolves.toEqual({
      current_active_orders: 3,
      concurrent_max: 12,
      utilization_pct: 25,
      accepts_orders: true,
    });
  });
});
