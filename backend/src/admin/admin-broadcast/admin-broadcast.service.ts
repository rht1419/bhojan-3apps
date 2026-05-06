import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';

@Injectable()
export class AdminBroadcastService {
  constructor(private readonly prisma: PrismaService) {}

  async sendBroadcast(dto: any) {
    // TODO: EP-157 — create BroadcastCampaign record, enqueue notification-fanout job
    // Targets: ALL | TENANT:{id} | VENDOR:{id} | SEGMENT:{tag}
  }

  async listBroadcasts() {
    // TODO: EP-158 — paginate BroadcastCampaign records newest first
  }

  async getBroadcastStats(id: string) {
    // TODO: EP-159 — return sent_count, delivered_count, read_count for a campaign
  }
}
