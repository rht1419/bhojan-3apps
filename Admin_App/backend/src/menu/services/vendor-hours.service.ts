import { Injectable, NotFoundException, ForbiddenException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';
import { MenuRealtimeService } from './menu-realtime.service.js';
import { UpsertHoursDto } from '../dto/upsert-hours.dto.js';
import { CreateSlotDto } from '../dto/create-slot.dto.js';
import { UpdateSlotDto } from '../dto/update-slot.dto.js';

function computeIsOpen(schedules: { day_of_week: number; is_closed: boolean; open_time: string | null; close_time: string | null }[]): boolean {
  const now = new Date();
  // Current time in IST (UTC+5:30)
  const istDate = new Date(now.getTime() + 5.5 * 60 * 60 * 1000);
  const istDow = istDate.getUTCDay(); // 0=Sun, 1=Mon...6=Sat
  
  // Map JS DOW (0=Sun...6=Sat) to Project DOW (0=Mon...6=Sun)
  const projDow = istDow === 0 ? 6 : istDow - 1;
  
  const istHours = istDate.getUTCHours();
  const istMinutes = istDate.getUTCMinutes();
  const totalIstMinutes = istHours * 60 + istMinutes;

  const todaySchedule = schedules.find((s) => s.day_of_week === projDow);
  if (!todaySchedule || todaySchedule.is_closed) return false;
  if (!todaySchedule.open_time || !todaySchedule.close_time) return false;
  
  // Convert UTC stored times back to IST for comparison
  const openIst = utcToIst(todaySchedule.open_time);
  const closeIst = utcToIst(todaySchedule.close_time);
  
  const [oh, om] = openIst.split(':').map(Number);
  const [ch, cm] = closeIst.split(':').map(Number);
  
  const openTotal = oh * 60 + om;
  const closeTotal = ch * 60 + cm;
  
  if (closeTotal > openTotal) {
    return totalIstMinutes >= openTotal && totalIstMinutes < closeTotal;
  } else {
    // Overnight: e.g. 22:00 to 02:00
    return totalIstMinutes >= openTotal || totalIstMinutes < closeTotal;
  }
}

export function istToUtc(timeIst: string): string {
  const [h, m] = timeIst.split(':').map(Number);
  const utcMin = ((h * 60 + m - 330) % 1440 + 1440) % 1440;
  return `${String(Math.floor(utcMin / 60)).padStart(2, '0')}:${String(utcMin % 60).padStart(2, '0')}`;
}

export function utcToIst(timeUtc: string): string {
  const [h, m] = timeUtc.split(':').map(Number);
  const istMin = (h * 60 + m + 330) % 1440;
  return `${String(Math.floor(istMin / 60)).padStart(2, '0')}:${String(istMin % 60).padStart(2, '0')}`;
}

/**
 * Returns the set of category IDs that are currently active based on schedule slots.
 * If the vendor has no slots defined for today, returns null (meaning: show all categories).
 */
export function getActiveSlotCategoryIds(
  slots: { days_of_week: number[]; start_time: string; end_time: string; slot_categories: { category_id: string }[] }[],
): Set<string> | null {
  const now = new Date();
  const istDate = new Date(now.getTime() + 5.5 * 60 * 60 * 1000);
  const istDow = istDate.getUTCDay(); 
  const istHours = istDate.getUTCHours();
  const istMinutes = istDate.getUTCMinutes();
  const nowMinIst = istHours * 60 + istMinutes;

  const todaySlots = slots.filter(
    (s) => s.days_of_week.includes(istDow === 0 ? 6 : istDow - 1) || s.days_of_week.includes(-1),
  );
  if (todaySlots.length === 0) return null;

  const activeIds = new Set<string>();
  for (const slot of todaySlots) {
    const [sh_ist, sm_ist] = utcToIst(slot.start_time).split(':').map(Number);
    const [eh_ist, em_ist] = utcToIst(slot.end_time).split(':').map(Number);
    const startTotal = sh_ist * 60 + sm_ist;
    const endTotal = eh_ist * 60 + em_ist;

    if (nowMinIst >= startTotal && nowMinIst < endTotal) {
      for (const sc of slot.slot_categories) activeIds.add(sc.category_id);
    }
  }
  return activeIds;
}

@Injectable()
export class VendorHoursService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly redis: RedisService,
    private readonly menuRealtime: MenuRealtimeService,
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
        where: { vendor_id_day_of_week: { vendor_id: vpId, day_of_week: s.day_of_week } },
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

    const allSchedules = await this.prisma.vendorSchedule.findMany({ where: { vendor_id: vpId } });
    const isOpen = computeIsOpen(allSchedules);
    const vp = await this.prisma.vendorProfile.update({
      where: { id: vpId },
      data: { is_open: isOpen },
      include: { tenant_mappings: { select: { site_id: true } } },
    });

    // Broadcast status change in real-time
    this.menuRealtime.broadcastVendorStatus(vpId, isOpen);

    if (vp.tenant_mappings) {
      await Promise.all(
        vp.tenant_mappings.filter((m) => m.site_id).map((m) => this.redis.delSiteVendorList(m.site_id!)),
      );
    }

    return this.getHours(userId);
  }

  // GET /vendor/hours/slots
  async getSlots(userId: string) {
    const vp = await this.prisma.vendorProfile.findUnique({
      where: { user_id: userId },
      select: { id: true, can_edit_slots: true },
    });
    if (!vp) throw new NotFoundException('Vendor profile not found');
    const slots = await this.prisma.vendorScheduleSlot.findMany({
      where: { vendor_id: vp.id },
      include: {
        slot_categories: {
          include: { category: { select: { id: true, name: true } } },
        },
      },
      orderBy: { start_time: 'asc' },
    });
    return {
      can_edit_slots: vp.can_edit_slots,
      slots: slots.map((s) => ({
        id: s.id,
        days_of_week: s.days_of_week,
        start_time_ist: utcToIst(s.start_time),
        end_time_ist: utcToIst(s.end_time),
        label: s.label,
        categories: s.slot_categories.map((sc) => ({ id: sc.category.id, name: sc.category.name })),
      })),
    };
  }

  // POST /vendor/hours/slots
  async createSlot(userId: string, dto: CreateSlotDto) {
    const vpId = await this.getVendorProfileId(userId);
    const vp = await this.prisma.vendorProfile.findUnique({
      where: { id: vpId },
      select: { can_edit_slots: true },
    });
    if (!vp?.can_edit_slots) {
      throw new ForbiddenException({
        code: 'SLOT_ACCESS_DENIED',
        message: 'Slot management has been restricted by admin.',
      });
    }
    const slot = await this.prisma.vendorScheduleSlot.create({
      data: {
        vendor_id: vpId,
        days_of_week: dto.days_of_week,
        start_time: istToUtc(dto.start_time_ist),
        end_time: istToUtc(dto.end_time_ist),
        label: dto.label,
        slot_categories: {
          create: dto.category_ids.map((cid) => ({ category_id: cid })),
        },
      },
      include: {
        slot_categories: { include: { category: { select: { id: true, name: true } } } },
      },
    });
    await this._clearMenuCache(vpId);
    return {
      id: slot.id,
      days_of_week: slot.days_of_week,
      start_time_ist: utcToIst(slot.start_time),
      end_time_ist: utcToIst(slot.end_time),
      label: slot.label,
      categories: slot.slot_categories.map((sc) => ({ id: sc.category.id, name: sc.category.name })),
    };
  }

  // PATCH /vendor/hours/slots/:id
  async updateSlot(userId: string, slotId: string, dto: UpdateSlotDto) {
    const vpId = await this.getVendorProfileId(userId);
    const vp = await this.prisma.vendorProfile.findUnique({
      where: { id: vpId },
      select: { can_edit_slots: true },
    });
    if (!vp?.can_edit_slots) {
      throw new ForbiddenException({
        code: 'SLOT_ACCESS_DENIED',
        message: 'Slot management has been restricted by admin.',
      });
    }
    await this._assertOwnsSlot(vpId, slotId);

    await this.prisma.vendorScheduleSlot.update({
      where: { id: slotId },
      data: {
        ...(dto.days_of_week !== undefined && { days_of_week: dto.days_of_week }),
        ...(dto.start_time_ist && { start_time: istToUtc(dto.start_time_ist) }),
        ...(dto.end_time_ist && { end_time: istToUtc(dto.end_time_ist) }),
        ...(dto.label !== undefined && { label: dto.label }),
        ...(dto.category_ids !== undefined && {
          slot_categories: {
            deleteMany: {},
            create: dto.category_ids.map((cid) => ({ category_id: cid })),
          },
        }),
      },
    });
    await this._clearMenuCache(vpId);
    return this.getSlots(userId);
  }

  // DELETE /vendor/hours/slots/:id
  async deleteSlot(userId: string, slotId: string) {
    const vpId = await this.getVendorProfileId(userId);
    const vp = await this.prisma.vendorProfile.findUnique({
      where: { id: vpId },
      select: { can_edit_slots: true },
    });
    if (!vp?.can_edit_slots) {
      throw new ForbiddenException({
        code: 'SLOT_ACCESS_DENIED',
        message: 'Slot management has been restricted by admin.',
      });
    }
    await this._assertOwnsSlot(vpId, slotId);
    await this.prisma.vendorScheduleSlot.delete({ where: { id: slotId } });
    await this._clearMenuCache(vpId);
    return { message: 'Slot deleted' };
  }

  private async _assertOwnsSlot(vpId: string, slotId: string) {
    const slot = await this.prisma.vendorScheduleSlot.findUnique({ where: { id: slotId } });
    if (!slot) throw new NotFoundException('Slot not found');
    if (slot.vendor_id !== vpId) throw new ForbiddenException('Not your slot');
  }

  private async _clearMenuCache(vpId: string) {
    const keys = await this.redis.keys(`menu:${vpId}:*`);
    if (keys.length) await this.redis.del(...keys);
  }
}
