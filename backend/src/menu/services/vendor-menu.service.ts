import { Injectable, NotFoundException, ForbiddenException, BadRequestException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PrismaService } from '../../prisma/prisma.service.js';
import { RedisService } from '../../redis/redis.service.js';
import { CreateCategoryDto } from '../dto/create-category.dto.js';
import { CreateMenuItemDto } from '../dto/create-menu-item.dto.js';
import { UpdateMenuItemDto } from '../dto/update-menu-item.dto.js';
import { ToggleAvailabilityDto } from '../dto/toggle-availability.dto.js';
import { MenuRealtimeService } from './menu-realtime.service.js';

@Injectable()
export class VendorMenuService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly redis: RedisService,
    private readonly menuRealtime: MenuRealtimeService,
    private readonly config: ConfigService,
  ) {}

  private async clearMenuCache(vpId: string): Promise<void> {
    const keys = await this.redis.keys(`menu:${vpId}:*`);
    if (keys.length) await this.redis.del(...keys);
  }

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
    const { variants, attributes, ...itemData } = dto;
    const item = await this.prisma.menuItem.create({
      data: {
        ...itemData,
        vendor_id: vpId,
        attributes: attributes ? (attributes as any) : undefined,
      },
    });
    if (variants && variants.length > 0) {
      await this.prisma.itemVariant.createMany({
        data: variants.map((v) => ({
          item_id: item.id,
          name: v.name,
          price_delta: v.price_delta,
        })),
      });
    }
    await this.clearMenuCache(vpId);
    return item;
  }

  // EP-65
  async updateItem(userId: string, itemId: string, dto: UpdateMenuItemDto) {
    await this.assertOwnsItem(userId, itemId);
    const existing = await this.prisma.menuItem.findUniqueOrThrow({ where: { id: itemId } });
    const { variants, attributes, ...itemData } = dto;
    const updated = await this.prisma.menuItem.update({
      where: { id: itemId },
      data: {
        ...itemData,
        attributes: attributes ? (attributes as any) : undefined,
      } as any,
    });
    if (variants !== undefined) {
      await this.prisma.itemVariant.deleteMany({ where: { item_id: itemId } });
      if (variants.length > 0) {
        await this.prisma.itemVariant.createMany({
          data: variants.map((v) => ({
            item_id: itemId,
            name: v.name,
            price_delta: v.price_delta,
          })),
        });
      }
    }
    await this.clearMenuCache(existing.vendor_id);
    if (dto.is_available !== undefined && dto.is_available !== existing.is_available) {
      this.menuRealtime.broadcastMenuOos(existing.vendor_id, itemId, updated.is_available);
    }
    return updated;
  }

  // EP-66
  async toggleAvailability(userId: string, itemId: string, dto: ToggleAvailabilityDto) {
    await this.assertOwnsItem(userId, itemId);
    const existing = await this.prisma.menuItem.findUniqueOrThrow({ where: { id: itemId } });
    const updated = await this.prisma.menuItem.update({
      where: { id: itemId },
      data: { is_available: dto.is_available },
    });
    await this.clearMenuCache(existing.vendor_id);
    this.menuRealtime.broadcastMenuOos(existing.vendor_id, itemId, updated.is_available);
    return updated;
  }

  // EP-67
  async deleteItem(userId: string, itemId: string) {
    await this.assertOwnsItem(userId, itemId);
    const item = await this.prisma.menuItem.findUniqueOrThrow({ where: { id: itemId } });
    await this.prisma.menuItem.delete({ where: { id: itemId } });
    await this.clearMenuCache(item.vendor_id);
    return { message: 'Item deleted' };
  }

  async uploadMenuImage(userId: string, file: any) {
    if (!file) throw new BadRequestException({ code: 'NO_FILE', message: 'No file provided.' });

    const supabaseUrl = this.config.getOrThrow<string>('SUPABASE_URL');
    const serviceKey = this.config.getOrThrow<string>('SUPABASE_SERVICE_ROLE_KEY');
    const bucket = this.config.get<string>('SUPABASE_STORAGE_BUCKET_MENU') ?? 'bhojan-menu-images';

    const ext = file.mimetype === 'image/png' ? 'png' : 'jpg';
    const vpId = await this.getVendorProfileId(userId);
    const path = `${vpId}/${Date.now()}.${ext}`;

    const response = await fetch(`${supabaseUrl}/storage/v1/object/${bucket}/${path}`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${serviceKey}`,
        'Content-Type': file.mimetype,
        'x-upsert': 'true',
      },
      body: new Uint8Array(file.buffer),
    });

    if (!response.ok) {
      const body = await response.text();
      throw new BadRequestException({ code: 'UPLOAD_FAILED', message: `Image upload failed: ${body}` });
    }

    return { url: `${supabaseUrl}/storage/v1/object/public/${bucket}/${path}` };
  }

  private async assertOwnsItem(userId: string, itemId: string) {
    const vpId = await this.getVendorProfileId(userId);
    const item = await this.prisma.menuItem.findUnique({ where: { id: itemId } });
    if (!item) throw new NotFoundException('Menu item not found');
    if (item.vendor_id !== vpId) throw new ForbiddenException('Not your item');
  }
}
