import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import { CreateHolidayDto } from './dto/create-holiday.dto.js';

@Injectable()
export class VendorHolidaysService {
  constructor(private readonly prisma: PrismaService) {}

  private async resolveVendor(userId: string) {
    const vendor = await this.prisma.vendorProfile.findUnique({ where: { user_id: userId } });
    if (!vendor) throw new NotFoundException({ code: 'VENDOR_NOT_FOUND', message: 'Vendor profile not found.' });
    return vendor;
  }

  async createHoliday(userId: string, dto: CreateHolidayDto) {
    const vendor = await this.resolveVendor(userId);

    const holidayDate = new Date(dto.date);
    const today = new Date();
    today.setUTCHours(0, 0, 0, 0);
    if (holidayDate < today) {
      throw new BadRequestException({ code: 'INVALID_HOLIDAY_DATE', message: 'Holiday date cannot be in the past.' });
    }

    const existing = await this.prisma.vendorHoliday.findUnique({
      where: { vendor_id_date: { vendor_id: vendor.id, date: holidayDate } },
    });
    if (existing) throw new ConflictException({ code: 'HOLIDAY_ALREADY_EXISTS', message: 'A holiday already exists for this date.' });

    const holiday = await this.prisma.vendorHoliday.create({
      data: { vendor_id: vendor.id, date: holidayDate, reason: dto.reason },
    });
    return holiday;
  }

  async listHolidays(userId: string, from?: string, to?: string) {
    const vendor = await this.resolveVendor(userId);

    const fromDate = from ? new Date(from) : new Date();
    fromDate.setUTCHours(0, 0, 0, 0);
    const toDate = to ? new Date(to) : new Date(fromDate.getTime() + 90 * 24 * 60 * 60 * 1000);
    toDate.setUTCHours(23, 59, 59, 999);

    const holidays = await this.prisma.vendorHoliday.findMany({
      where: { vendor_id: vendor.id, date: { gte: fromDate, lte: toDate } },
      orderBy: { date: 'asc' },
    });
    return { data: holidays, total: holidays.length };
  }

  async deleteHoliday(userId: string, id: string) {
    const vendor = await this.resolveVendor(userId);
    const holiday = await this.prisma.vendorHoliday.findUnique({ where: { id } });
    if (!holiday) throw new NotFoundException({ code: 'HOLIDAY_NOT_FOUND', message: 'Holiday not found.' });
    if (holiday.vendor_id !== vendor.id) throw new ForbiddenException({ code: 'FORBIDDEN', message: 'This holiday does not belong to your vendor.' });

    await this.prisma.vendorHoliday.delete({ where: { id } });
    return { success: true };
  }
}
