import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';

@Injectable()
export class AdminOrdersService {
  constructor(private readonly prisma: PrismaService) {}

  async listOrders(query: any) {
    // TODO: EP-151 — paginated order list with filters: status, vendor_id, tenant_id, date range
  }

  async getOrder(id: string) {
    // TODO: EP-152 — full order detail with items, history, user, vendor
  }

  async updateStatus(id: string, dto: any) {
    // TODO: EP-153 — admin force-set order status, append OrderStatusHistory, emit WS event
  }

  async assignVendor(id: string, dto: any) {
    // TODO: EP-154 — re-assign order to a different vendor_profile_id, notify both vendors
  }

  async issueRefund(id: string, dto: any) {
    // TODO: EP-155 — enqueue refund-processing job, record refund in WalletTransaction
  }

  async getAnalytics(from?: string, to?: string) {
    // TODO: EP-156 — aggregate order counts, revenue, avg order value by date range
  }
}
