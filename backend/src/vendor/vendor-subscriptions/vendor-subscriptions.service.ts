import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';

@Injectable()
export class VendorSubscriptionsService {
  constructor(private readonly prisma: PrismaService) {}

  async listSubscriptions() {
    // TODO: EP-138 — query RecurringOrder where vendor_id = me.vendor_profile_id
  }

  async pauseSubscription(id: string, dto: any) {
    // TODO: EP-139 — paused_by_role = "VENDOR", notify user via FCM
  }

  async resumeSubscription(id: string) {
    // TODO: EP-140 — close SubscriptionPause, recompute next_order_at, notify user
  }
}
