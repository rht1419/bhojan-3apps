import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { FcmService } from './fcm.service.js';

@Injectable()
export class NotificationsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly fcm: FcmService,
  ) {}

  async registerDevice(dto: any) {
    // TODO: EP-143 — upsert DeviceToken on (user_id, device_id), store fcm_token + platform
  }

  async listNotifications(cursor?: string, limit = 20) {
    // TODO: EP-144 — paginate NotificationLog for authenticated user, newest first
  }

  async markRead(id: string) {
    // TODO: EP-145 — set read_at = now() on NotificationLog row belonging to user
  }

  async markAllRead() {
    // TODO: EP-146 — bulk update NotificationLog where user_id = me AND read_at IS NULL
  }

  async unreadCount() {
    // TODO: EP-147 — COUNT NotificationLog where user_id = me AND read_at IS NULL
  }
}
