import { Injectable, NotFoundException, ForbiddenException } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.service.js';
import { CreateCategoryDto } from '../dto/create-category.dto.js';
import { CreateMenuItemDto } from '../dto/create-menu-item.dto.js';
import { UpdateMenuItemDto } from '../dto/update-menu-item.dto.js';
import { ToggleAvailabilityDto } from '../dto/toggle-availability.dto.js';

@Injectable()
export class VendorMenuService {
  constructor(private readonly prisma: PrismaService) {}

  private async getVendorProfileId(userId: string): Promise<string> {
    const vp = await this.prisma.vendorProfile.findUnique({ where: { user_id: userId } });
    if (!vp) throw new NotFoundException('Vendor profile not found');
    return vp.id;
  }

  // EP-62
  async getCategories(userId: string) {
    const vpId = await this.getVendorProfileId(userId);
    return this.prisma.menuCategory.findMany({
      where: { vendor_id: vpId },
      orderBy: { display_order: 'asc' },
    });
  }

  // EP-63
  async createCategory(userId: string, dto: CreateCategoryDto) {
    const vpId = await this.getVendorProfileId(userId);
    return this.prisma.menuCategory.create({
      data: { ...dto, vendor_id: vpId },
    });
  }

  // EP-61
  async getItems(userId: string) {
    const vpId = await this.getVendorProfileId(userId);
    return this.prisma.menuItem.findMany({
      where: { vendor_id: vpId },
      include: {
        category: { select: { id: true, name: true } },
        variants: true,
        addons: true,
      },
      orderBy: { created_at: 'desc' },
    });
  }

  // EP-64
  async createItem(userId: string, dto: CreateMenuItemDto) {
    const vpId = await this.getVendorProfileId(userId);
    return this.prisma.menuItem.create({
      data: { ...dto, vendor_id: vpId },
    });
  }

  // EP-65
  async updateItem(userId: string, itemId: string, dto: UpdateMenuItemDto) {
    await this.assertOwnsItem(userId, itemId);
    return this.prisma.menuItem.update({ where: { id: itemId }, data: dto });
  }

  // EP-66
  async toggleAvailability(userId: string, itemId: string, dto: ToggleAvailabilityDto) {
    await this.assertOwnsItem(userId, itemId);
    return this.prisma.menuItem.update({
      where: { id: itemId },
      data: { is_available: dto.is_available },
    });
  }

  // EP-67
  async deleteItem(userId: string, itemId: string) {
    await this.assertOwnsItem(userId, itemId);
    await this.prisma.menuItem.delete({ where: { id: itemId } });
    return { message: 'Item deleted' };
  }

  private async assertOwnsItem(userId: string, itemId: string) {
    const vpId = await this.getVendorProfileId(userId);
    const item = await this.prisma.menuItem.findUnique({ where: { id: itemId } });
    if (!item) throw new NotFoundException('Menu item not found');
    if (item.vendor_id !== vpId) throw new ForbiddenException('Not your item');
  }
}
