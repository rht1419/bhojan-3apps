import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';

@Injectable()
export class VendorHolidaysService {
  constructor(private readonly prisma: PrismaService) {}

  async createHoliday(dto: any) {
    // TODO: EP-141
    // Validate date not in past, no duplicate (vendor_id, date)
    // If pre-orders exist for this date → enqueue vendor-pre-order-alert
  }

  async listHolidays(from?: string, to?: string) {
    // TODO: EP-142 — default range: today → +90 days
  }

  async deleteHoliday(id: string) {
    // TODO: validate belongs to vendor, delete VendorHoliday
  }
}
