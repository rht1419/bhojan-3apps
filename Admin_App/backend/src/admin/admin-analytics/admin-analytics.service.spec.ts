import { AdminAnalyticsService } from './admin-analytics.service';

describe('AdminAnalyticsService', () => {
  const prisma = {
    recurringOrder: { findMany: jest.fn() },
  };

  const service = new AdminAnalyticsService(prisma as never);

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('getRecurringSummary returns empty aggregates when no records', async () => {
    prisma.recurringOrder.findMany.mockResolvedValue([]);

    const result = await service.getRecurringSummary();

    expect(result).toEqual(expect.objectContaining({
      by_tenant: [],
      summary: expect.objectContaining({ total_active: 0, total_paused: 0, total_cancelled: 0 }),
      period: { from: null, to: null },
    }));
  });

  it('getRecurringSummary correctly aggregates active/paused/cancelled counts by tenant_id', async () => {
    prisma.recurringOrder.findMany.mockResolvedValue([
      { tenant_id: 't1', is_active: true, pauses: [], generated_orders: [] },
      { tenant_id: 't1', is_active: true, pauses: [{ id: 'p1' }], generated_orders: [] },
      { tenant_id: 't2', is_active: false, pauses: [], generated_orders: [] },
    ]);

    const result = await service.getRecurringSummary();

    expect(result.by_tenant).toEqual([
      { tenant_id: 't1', active_count: 1, paused_count: 1, cancelled_count: 0, total_generated_orders: 0 },
      { tenant_id: 't2', active_count: 0, paused_count: 0, cancelled_count: 1, total_generated_orders: 0 },
    ]);
    expect(result.summary).toEqual(expect.objectContaining({ total_active: 1, total_paused: 1, total_cancelled: 1 }));
  });

  it('getRecurringSummary filters by from and to date range when provided', async () => {
    prisma.recurringOrder.findMany.mockResolvedValue([]);

    await service.getRecurringSummary('2026-05-01', '2026-05-07');

    expect(prisma.recurringOrder.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: {
          created_at: {
            gte: new Date('2026-05-01'),
            lte: new Date('2026-05-07'),
          },
        },
      }),
    );
  });
});
