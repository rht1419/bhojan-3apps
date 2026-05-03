import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';
import { UpsertHoursDto } from '../dto/upsert-hours.dto.js';

// IST is UTC+5:30; we store open/close times as UTC strings in VendorSchedule
function istToUtc(timeIst: string): string {
  const [h, m] = timeIst.split(':').map(Number);
  const totalMinutesIst = h * 60 + m;
  const totalMinutesUtc = totalMinutesIst - 330; // subtract 5h30m
  const utcH = Math.floor(((totalMinutesUtc % 1440) + 1440) % 1440 / 60);
  const utcM = ((totalMinutesUtc % 1440) + 1440) % 1440 % 60;
  return `${String(utcH).padStart(2, '0')}:${String(utcM).padStart(2, '0')}`;
}

function utcToIst(timeUtc: string): string {
  const [h, m] = timeUtc.split(':').map(Number);
  const totalMinutesUtc = h * 60 + m;
  const totalMinutesIst = (totalMinutesUtc + 330) % 1440;
  const istH = Math.floor(totalMinutesIst / 60);
  const istM = totalMinutesIst % 60;
  return `${String(istH).padStart(2, '0')}:${String(istM).padStart(2, '0')}`;
}

@Injectable()
export class VendorHoursService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly redis: RedisService,
  ) {}

  private async getVendorProfileId(userId: string): Promise<string> {
    const vp = await this.prisma.vendorProfile.findUnique({ where: { user_id: userId } });
    if (!vp) throw new NotFoundException('Vendor profile not found');
    return vp.id;
  }

  // EP-68
  async getHours(userId: string) {
    const vpId = await this.getVendorProfileId(userId);
    const schedules = await this.prisma.vendorSchedule.findMany({
      where: { vendor_id: vpId },
      orderBy: { day_of_week: 'asc' },
    });
    return schedules.map((s) => ({
      ...s,
      open_time_ist: s.open_time ? utcToIst(s.open_time) : null,
      close_time_ist: s.close_time ? utcToIst(s.close_time) : null,
    }));
  }

  // EP-69
  async upsertHours(userId: string, dto: UpsertHoursDto) {
    const vpId = await this.getVendorProfileId(userId);
    const ops = dto.schedules.map((s) =>
      this.prisma.vendorSchedule.upsert({
        where: {
          vendor_id_day_of_week: {
            vendor_id: vpId,
            day_of_week: s.day_of_week,
          },
        },
        update: {
          is_closed: s.is_closed,
          open_time: s.open_time_ist ? istToUtc(s.open_time_ist) : '00:00',
          close_time: s.close_time_ist ? istToUtc(s.close_time_ist) : '00:00',
        },
        create: {
          vendor_id: vpId,
          day_of_week: s.day_of_week,
          is_closed: s.is_closed,
          open_time: s.open_time_ist ? istToUtc(s.open_time_ist) : '00:00',
          close_time: s.close_time_ist ? istToUtc(s.close_time_ist) : '00:00',
        },
      }),
    );
    await this.prisma.$transaction(ops);

    // Invalidate vendor list cache so open/closed status updates immediately
    const vp = await this.prisma.vendorProfile.findUnique({
      where: { id: vpId },
      include: { tenant_mappings: { select: { site_id: true } } },
    });
    if (vp?.tenant_mappings) {
      await Promise.all(
        vp.tenant_mappings.filter((m) => m.site_id).map((m) => this.redis.delSiteVendorList(m.site_id!)),
      );
    }

    return this.getHours(userId);
  }
}
