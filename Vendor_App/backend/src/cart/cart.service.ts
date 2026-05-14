import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectQueue } from '@nestjs/bull';
import type { Queue } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { RedisService } from '../redis/redis.service.js';
import { AddCartItemDto } from './dto/add-cart-item.dto.js';
import { UpdateCartItemDto } from './dto/update-cart-item.dto.js';
import type { ItemVariant } from '@prisma/client';

@Injectable()
export class CartService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly redis: RedisService,
    @InjectQueue('cart-abandonment') private readonly abandonmentQueue: Queue,
  ) {}

  /** Bump version when cart JSON shape changes so stale Redis entries are not reused. */
  private cartCacheKey(userId: string, vendorId: string): string {
    return `cart:v2:${userId}:${vendorId}`;
  }

  async addItem(userId: string, dto: AddCartItemDto) {
    // 1. Validate vendor
    const vendor = await this.prisma.vendorProfile.findUnique({ where: { id: dto.vendor_id } });
    if (!vendor) throw new NotFoundException({ code: 'VENDOR_NOT_FOUND', message: 'Vendor not found.' });
    if (!vendor.accepts_orders) throw new BadRequestException({ code: 'VENDOR_NOT_ACCEPTING_ORDERS', message: 'This vendor is not accepting orders right now.' });
    if (!vendor.is_open) throw new BadRequestException({ code: 'VENDOR_CLOSED', message: 'This vendor is currently closed.' });

    // Check vendor holiday for today (IST)
    const cartTodayIst = new Date(Date.now() + 5.5 * 60 * 60 * 1000);
    const cartTodayMidnight = new Date(
      Date.UTC(cartTodayIst.getUTCFullYear(), cartTodayIst.getUTCMonth(), cartTodayIst.getUTCDate()),
    );
    const vendorHoliday = await this.prisma.vendorHoliday.findUnique({
      where: { vendor_id_date: { vendor_id: vendor.id, date: cartTodayMidnight } },
      select: { id: true, reason: true },
    });
    if (vendorHoliday) {
      throw new BadRequestException({
        code: 'VENDOR_HOLIDAY',
        message: vendorHoliday.reason
          ? `This vendor is closed today: ${vendorHoliday.reason}`
          : 'This vendor is closed today.',
      });
    }

    // 2. Validate menu item
    const item = await this.prisma.menuItem.findUnique({ where: { id: dto.menu_item_id } });
    if (!item || item.vendor_id !== dto.vendor_id) throw new NotFoundException({ code: 'ITEM_NOT_FOUND', message: 'Menu item not found.' });
    if (!item.is_active || !item.is_available) throw new BadRequestException({ code: 'ITEM_UNAVAILABLE', message: 'This item is currently unavailable.' });

    // 3. Validate variant
    let variant: ItemVariant | null = null;
    if (dto.variant_id) {
      variant = await this.prisma.itemVariant.findUnique({ where: { id: dto.variant_id } });
      if (!variant || variant.item_id !== dto.menu_item_id) throw new NotFoundException({ code: 'VARIANT_NOT_FOUND', message: 'Variant not found.' });
      if (!variant.is_active) throw new BadRequestException({ code: 'VARIANT_UNAVAILABLE', message: 'This variant is currently unavailable.' });
    }

    // 4. Validate and fetch addons (when client sends addon_ids)
    let addonsData: { id: string; name: string; price: number }[] = [];
    if (dto.addon_ids?.length) {
      const addons = await this.prisma.itemAddon.findMany({ where: { id: { in: dto.addon_ids }, item_id: dto.menu_item_id, is_active: true } });
      if (addons.length !== dto.addon_ids.length) throw new BadRequestException({ code: 'INVALID_ADDONS', message: 'One or more addons are invalid or unavailable.' });
      addonsData = addons.map(a => ({ id: a.id, name: a.name, price: Number(a.price) }));
    }

    // 5. Upsert CartSession
    let session = await this.prisma.cartSession.findFirst({ where: { user_id: userId, vendor_id: dto.vendor_id, status: 'ACTIVE' } });
    if (!session) {
      session = await this.prisma.cartSession.create({
        data: { user_id: userId, tenant_id: dto.tenant_id, vendor_id: dto.vendor_id, status: 'ACTIVE' },
      });
    }

    // 6. Upsert CartItem (match on cart_id + item_id + variant_id)
    const existingItem = await this.prisma.cartItem.findFirst({ where: { cart_id: session.id, item_id: dto.menu_item_id, variant_id: dto.variant_id ?? null } });

    // Effective addons: explicit addon_ids on this request, else keep existing row's addons when merging quantity
    let effectiveAddons: { id: string; name: string; price: number }[];
    if (dto.addon_ids !== undefined) {
      effectiveAddons = dto.addon_ids.length === 0 ? [] : addonsData;
    } else if (existingItem?.addons != null && Array.isArray(existingItem.addons)) {
      effectiveAddons = (existingItem.addons as { id?: string; name?: string; price?: number }[]).map(a => ({
        id: String(a.id ?? ''),
        name: String(a.name ?? ''),
        price: Number(a.price ?? 0),
      }));
    } else {
      effectiveAddons = [];
    }

    const addonTotal = effectiveAddons.reduce((s, a) => s + a.price, 0);
    const unitPrice = Number(item.base_price) + Number(variant?.price_delta ?? 0) + addonTotal;
    const subtotal = unitPrice * dto.quantity;

    let cartItem;
    if (existingItem) {
      const newQty = existingItem.quantity + dto.quantity;
      cartItem = await this.prisma.cartItem.update({
        where: { id: existingItem.id },
        data: {
          quantity: newQty,
          unit_price: unitPrice,
          subtotal: unitPrice * newQty,
          addons: effectiveAddons.length ? effectiveAddons : undefined,
        },
      });
    } else {
      cartItem = await this.prisma.cartItem.create({
          data: {
            cart_id: session.id, user_id: userId, vendor_id: dto.vendor_id, tenant_id: dto.tenant_id,
            item_id: dto.menu_item_id, variant_id: dto.variant_id ?? null,
            quantity: dto.quantity, unit_price: unitPrice, subtotal,
            addons: effectiveAddons.length ? effectiveAddons : undefined,
            notes: dto.notes ?? undefined,
          },
      });
    }

    // 7. Refresh abandonment job + invalidate cache
    await this.refreshAbandonmentJob(userId, session.id, dto.vendor_id);

    return {
      cart_item_id: cartItem.id,
      cart_id: session.id,
      item_id: cartItem.item_id,
      variant_id: cartItem.variant_id,
      quantity: cartItem.quantity,
      unit_price: Number(cartItem.unit_price),
      subtotal: Number(cartItem.subtotal),
    };
  }

  async updateItem(userId: string, cartItemId: string, dto: UpdateCartItemDto) {
    const cartItem = await this.prisma.cartItem.findUnique({ where: { id: cartItemId } });
    if (!cartItem || cartItem.user_id !== userId) throw new NotFoundException({ code: 'CART_ITEM_NOT_FOUND', message: 'Cart item not found.' });

    // If quantity = 0, delegate to removeItem
    if (dto.quantity === 0) return this.removeItem(userId, cartItemId);

    const menuItem = await this.prisma.menuItem.findUnique({ where: { id: cartItem.item_id } });
    if (!menuItem) throw new NotFoundException({ code: 'ITEM_NOT_FOUND', message: 'Menu item not found.' });

    const targetVariantId = dto.variant_id !== undefined ? dto.variant_id : cartItem.variant_id;
    let variantDelta = 0;
    if (targetVariantId) {
      const variant = await this.prisma.itemVariant.findUnique({ where: { id: targetVariantId } });
      if (!variant || variant.item_id !== cartItem.item_id) throw new NotFoundException({ code: 'VARIANT_NOT_FOUND', message: 'Variant not found.' });
      if (!variant.is_active) throw new BadRequestException({ code: 'VARIANT_UNAVAILABLE', message: 'This variant is currently unavailable.' });
      variantDelta = Number(variant.price_delta);
    }

    let effectiveAddons: { id: string; name: string; price: number }[];
    if (dto.addon_ids !== undefined) {
      if (dto.addon_ids.length === 0) {
        effectiveAddons = [];
      } else {
        const addons = await this.prisma.itemAddon.findMany({ where: { id: { in: dto.addon_ids }, item_id: cartItem.item_id, is_active: true } });
        if (addons.length !== dto.addon_ids.length) throw new BadRequestException({ code: 'INVALID_ADDONS', message: 'One or more addons are invalid or unavailable.' });
        effectiveAddons = addons.map(a => ({ id: a.id, name: a.name, price: Number(a.price) }));
      }
    } else if (cartItem.addons != null && Array.isArray(cartItem.addons)) {
      effectiveAddons = (cartItem.addons as { id?: string; name?: string; price?: number }[]).map(a => ({
        id: String(a.id ?? ''),
        name: String(a.name ?? ''),
        price: Number(a.price ?? 0),
      }));
    } else {
      effectiveAddons = [];
    }

    const addonTotal = effectiveAddons.reduce((s, a) => s + a.price, 0);
    const unitPrice = Number(menuItem.base_price) + variantDelta + addonTotal;
    const newQty = dto.quantity ?? cartItem.quantity;

    const updated = await this.prisma.cartItem.update({
      where: { id: cartItemId },
      data: {
        quantity: newQty,
        variant_id: targetVariantId ?? null,
        unit_price: unitPrice,
        subtotal: unitPrice * newQty,
        addons: effectiveAddons.length ? effectiveAddons : undefined,
      },
    });

    await this.refreshAbandonmentJob(userId, cartItem.cart_id, cartItem.vendor_id);

    return { cart_item_id: updated.id, quantity: updated.quantity, unit_price: Number(updated.unit_price), subtotal: Number(updated.subtotal) };
  }

  async removeItem(userId: string, cartItemId: string) {
    const cartItem = await this.prisma.cartItem.findUnique({ where: { id: cartItemId } });
    if (!cartItem || cartItem.user_id !== userId) throw new NotFoundException({ code: 'CART_ITEM_NOT_FOUND', message: 'Cart item not found.' });

    await this.prisma.cartItem.delete({ where: { id: cartItemId } });

    // Check if cart is now empty
    const remaining = await this.prisma.cartItem.count({ where: { cart_id: cartItem.cart_id } });
    if (remaining === 0) {
      // Expire the session and cancel abandonment job
      await this.prisma.cartSession.update({ where: { id: cartItem.cart_id }, data: { status: 'EXPIRED' } });
      await this.cancelAbandonmentJob(userId, cartItem.cart_id);
      await this.redis.del(this.cartCacheKey(userId, cartItem.vendor_id));
    } else {
      await this.refreshAbandonmentJob(userId, cartItem.cart_id, cartItem.vendor_id);
    }

    return { success: true };
  }

  async getCart(userId: string, vendorId: string, tenantId: string) {
    const cacheKey = this.cartCacheKey(userId, vendorId);
    const cached = await this.redis.get(cacheKey);
    if (cached) return JSON.parse(cached);

    const session = await this.prisma.cartSession.findFirst({
      where: { user_id: userId, vendor_id: vendorId, status: 'ACTIVE' },
      include: {
        vendor: { select: { id: true, business_name: true } },
        items: {
          include: { item: { select: { id: true, name: true, image_url: true } }, variant: { select: { id: true, name: true } } },
          orderBy: { added_at: 'asc' },
        },
      },
    });

    if (!session) return { cart_id: null, vendor_id: vendorId, items: [], subtotal: 0, item_count: 0 };

    const result = {
      cart_id: session.id,
      vendor_id: session.vendor_id,
      tenant_id: session.tenant_id,
      vendor_name: session.vendor?.business_name ?? '',
      vendor: session.vendor
        ? { id: session.vendor.id, business_name: session.vendor.business_name }
        : undefined,
      status: session.status,
      items: session.items.map(ci => ({
        id: ci.id,
        item_id: ci.item_id,
        item_name: ci.item?.name,
        item_image_url: ci.item?.image_url ?? null,
        variant_id: ci.variant_id,
        variant_name: ci.variant?.name ?? null,
        quantity: ci.quantity,
        unit_price: Number(ci.unit_price),
        subtotal: Number(ci.subtotal),
        addons: ci.addons ?? [],
        notes: ci.notes ?? null,
      })),
      subtotal: session.items.reduce((sum, ci) => sum + Number(ci.subtotal), 0),
      item_count: session.items.reduce((sum, ci) => sum + ci.quantity, 0),
    };

    await this.redis.set(cacheKey, JSON.stringify(result), 60);
    return result;
  }

  async getTaxRules(tenantId: string, siteId?: string) {
    const cacheKey = `tax_rules:${tenantId}`;
    const cached = await this.redis.get(cacheKey);
    if (cached) return JSON.parse(cached);

    const rules = await this.prisma.taxRule.findMany({
      where: { tenant_id: tenantId, is_active: true },
      select: { id: true, category: true, label: true, rate: true },
      orderBy: { category: 'asc' },
    });

    const result = rules.map(r => ({ id: r.id, category: r.category, label: r.label, rate: Number(r.rate) }));
    await this.redis.set(cacheKey, JSON.stringify(result), 3600);
    return result;
  }

  async abandonCart(userId: string, vendorId: string) {
    const session = await this.prisma.cartSession.findFirst({ where: { user_id: userId, vendor_id: vendorId, status: 'ACTIVE' } });
    if (!session) throw new NotFoundException({ code: 'CART_NOT_FOUND', message: 'No active cart found for this vendor.' });

    await this.prisma.cartSession.update({ where: { id: session.id }, data: { status: 'ABANDONED' } });
    await this.cancelAbandonmentJob(userId, session.id);
    await this.redis.del(this.cartCacheKey(userId, vendorId));

    return { success: true };
  }

  // ── helpers ──────────────────────────────────────────────────────────────

  private async refreshAbandonmentJob(userId: string, cartId: string, vendorId: string): Promise<void> {
    // Cancel existing job if present
    await this.cancelAbandonmentJob(userId, cartId);

    // Enqueue new 30-min delayed job
    const job = await this.abandonmentQueue.add(
      'check-abandonment',
      { user_id: userId, cart_session_id: cartId, vendor_id: vendorId },
      { delay: 30 * 60 * 1000, jobId: `abandon:${cartId}:${Date.now()}` },
    );

    // Upsert CartAbandonmentJob row
    await this.prisma.cartAbandonmentJob.upsert({
      where: { user_id: userId },
      create: { user_id: userId, cart_id: cartId, bull_job_id: String(job.id), scheduled_at: new Date(Date.now() + 30 * 60 * 1000) },
      update: { cart_id: cartId, bull_job_id: String(job.id), scheduled_at: new Date(Date.now() + 30 * 60 * 1000), processed_at: null },
    });

    // Invalidate Redis cache
    await this.redis.del(this.cartCacheKey(userId, vendorId));
  }

  private async cancelAbandonmentJob(userId: string, cartId: string): Promise<void> {
    const existing = await this.prisma.cartAbandonmentJob.findUnique({ where: { user_id: userId } });
    if (existing) {
      const bullJob = await this.abandonmentQueue.getJob(existing.bull_job_id);
      await bullJob?.remove();
      await this.prisma.cartAbandonmentJob.delete({ where: { user_id: userId } }).catch(() => {});
    }
  }
}
