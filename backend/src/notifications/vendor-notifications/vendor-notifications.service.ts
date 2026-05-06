import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import { FcmService } from '../fcm.service.js';

@Injectable()
export class VendorNotificationsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly fcm: FcmService,
  ) {}

  async registerDevice(dto: any) {
    // TODO: EP-148 — upsert DeviceToken for vendor user (role = VENDOR)
  }

  async listNotifications() {
    // TODO: EP-149 — paginate NotificationLog for authenticated vendor user
  }

  async markRead(id: string) {
    // TODO: EP-150 — set read_at = now() on NotificationLog row belonging to vendor
  }
}
