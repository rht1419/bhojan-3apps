import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';

@Injectable()
export class VendorOrdersService {
  constructor(private readonly prisma: PrismaService) {}

  async listOrders(query: any) {
    // TODO: EP-123 — Redis: vendor_orders:{vendor_id}:{date}:{status} TTL 30s
  }

  async getOrder(id: string) {
    // TODO: EP-124
  }

  async updateStatus(id: string, dto: any) {
    // TODO: EP-125 — enforce transition graph, emit WebSocket, enqueue FCM
    // Transitions: PLACED→ACCEPTED, PLACED→REJECTED, ACCEPTED→PREPARING,
    //              PREPARING→READY, READY→COMPLETED, ACCEPTED→CANCELLED
    // On REJECTED/CANCELLED: create Refund + enqueue refund-processing
  }

  async editOrder(id: string, dto: any) {
    // TODO: EP-126 — gate: ACCEPTED or PREPARING only, create OrderEditHistory
  }

  async updateEta(id: string, dto: any) {
    // TODO: EP-127 — emit eta_updated WebSocket to user
  }

  async respondPriority(id: string, dto: any) {
    // TODO: EP-128 — update OrderPriorityLog, set Order.is_priority if APPROVED
  }

  async bulkAccept(dto: any) {
    // TODO: EP-129 — batch accept PLACED orders, same side effects as EP-125 ACCEPTED
  }

  async getBatchSummary() {
    // TODO: EP-130 — group active orders by item + status buckets
  }

  async batchStatus(dto: any) {
    // TODO: EP-131 — bulk status update, write BatchLog per item-order pair
  }

  async getStats(date?: string) {
    // TODO: EP-132 — Redis: vendor_stats:{vendor_id}:{date} TTL 60s
  }

  async getCapacityCheck(userId: string) {
    const vendor = await this.prisma.vendorProfile.findUnique({
      where: { user_id: userId },
      include: { settings: true },
    });
    if (!vendor) throw new NotFoundException({ code: 'VENDOR_NOT_FOUND', message: 'Vendor profile not found.' });

    const activeOrders = await this.prisma.order.count({
      where: { vendor_id: vendor.id, status: { in: ['ACCEPTED', 'PREPARING'] } },
    });

    const orderLimits = vendor.settings?.order_limits as { daily_max?: number; concurrent_max?: number } | null;
    const concurrentMax = orderLimits?.concurrent_max ?? 20;

    return {
      current_active_orders: activeOrders,
      concurrent_max: concurrentMax,
      utilization_pct: Math.round((activeOrders / concurrentMax) * 100),
      accepts_orders: vendor.accepts_orders,
    };
  }
}
