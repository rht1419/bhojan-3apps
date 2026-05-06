import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';

@Injectable()
export class VendorSettingsService {
  constructor(private readonly prisma: PrismaService) {}

  async getOrderLimits() {
    // TODO: EP-134 — return VendorSettings for authenticated vendor
  }

  async updateOrderLimits(dto: any) {
    // TODO: EP-135 — upsert VendorSettings on vendor_id
  }

  async updateCapacity(dto: any) {
    // TODO: EP-136 — quick toggle is_accepting_orders + pause_until
  }

  async getDisplayToken() {
    // TODO: EP-133 — generate if null, return display_mode_token
  }
}
