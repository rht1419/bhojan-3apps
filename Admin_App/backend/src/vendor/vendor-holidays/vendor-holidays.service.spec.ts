import { BadRequestException, ConflictException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { VendorHolidaysService } from './vendor-holidays.service';

describe('VendorHolidaysService', () => {
  const prisma = {
    vendorProfile: { findUnique: jest.fn() },
    vendorHoliday: { findUnique: jest.fn(), findMany: jest.fn(), create: jest.fn(), delete: jest.fn() },
  };

  const service = new VendorHolidaysService(prisma as never);

  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('createHoliday throws BadRequestException with code INVALID_HOLIDAY_DATE when date is yesterday', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    const yesterday = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();

    await expect(service.createHoliday('user-1', { date: yesterday })).rejects.toThrow(BadRequestException);

    await service.createHoliday('user-1', { date: yesterday }).catch((err: BadRequestException) => {
      expect(err.getResponse()).toMatchObject({ code: 'INVALID_HOLIDAY_DATE' });
    });
  });

  it('createHoliday throws ConflictException with code HOLIDAY_ALREADY_EXISTS when duplicate exists', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorHoliday.findUnique.mockResolvedValue({ id: 'h-1' });
    const tomorrow = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();

    await expect(service.createHoliday('user-1', { date: tomorrow })).rejects.toThrow(ConflictException);
  });

  it('createHoliday creates holiday successfully for a future date', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorHoliday.findUnique.mockResolvedValue(null);
    prisma.vendorHoliday.create.mockResolvedValue({ id: 'h-1' });
    const future = new Date(Date.now() + 48 * 60 * 60 * 1000).toISOString();

    await service.createHoliday('user-1', { date: future, reason: 'Festival' });

    expect(prisma.vendorHoliday.create).toHaveBeenCalledWith({
      data: { vendor_id: 'vp-1', date: new Date(future), reason: 'Festival' },
    });
  });

  it('listHolidays returns holidays in default range (today -> +90 days)', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorHoliday.findMany.mockResolvedValue([{ id: 'h-1' }]);

    const result = await service.listHolidays('user-1');

    expect(prisma.vendorHoliday.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({
          vendor_id: 'vp-1',
          date: expect.objectContaining({ gte: expect.any(Date), lte: expect.any(Date) }),
        }),
      }),
    );
    expect(result).toEqual({ data: [{ id: 'h-1' }], total: 1 });
  });

  it('deleteHoliday throws NotFoundException when holiday not found', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorHoliday.findUnique.mockResolvedValue(null);

    await expect(service.deleteHoliday('user-1', 'h-1')).rejects.toThrow(NotFoundException);
  });

  it('deleteHoliday throws ForbiddenException when holiday belongs to different vendor', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorHoliday.findUnique.mockResolvedValue({ id: 'h-1', vendor_id: 'vp-2' });

    await expect(service.deleteHoliday('user-1', 'h-1')).rejects.toThrow(ForbiddenException);
  });

  it('deleteHoliday deletes successfully when holiday belongs to vendor', async () => {
    prisma.vendorProfile.findUnique.mockResolvedValue({ id: 'vp-1' });
    prisma.vendorHoliday.findUnique.mockResolvedValue({ id: 'h-1', vendor_id: 'vp-1' });
    prisma.vendorHoliday.delete.mockResolvedValue({ id: 'h-1' });

    await expect(service.deleteHoliday('user-1', 'h-1')).resolves.toEqual({ success: true });
    expect(prisma.vendorHoliday.delete).toHaveBeenCalledWith({ where: { id: 'h-1' } });
  });
});
