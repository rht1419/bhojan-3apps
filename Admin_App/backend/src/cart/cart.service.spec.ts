import { BadRequestException, NotFoundException } from '@nestjs/common';
import { CartService } from './cart.service';

describe('CartService', () => {
  const prisma = {
    vendorProfile: { findUnique: jest.fn() },
    vendorHoliday: { findUnique: jest.fn() },
    menuItem: { findUnique: jest.fn() },
    itemVariant: { findUnique: jest.fn() },
    itemAddon: { findMany: jest.fn() },
    cartSession: { findFirst: jest.fn(), create: jest.fn(), update: jest.fn() },
    cartItem: {
      findFirst: jest.fn(),
      findUnique: jest.fn(),
      create: jest.fn(),
      update: jest.fn(),
      delete: jest.fn(),
      count: jest.fn(),
    },
    cartAbandonmentJob: { findUnique: jest.fn(), upsert: jest.fn(), delete: jest.fn() },
    taxRule: { findMany: jest.fn() },
  };

  const redis = {
    get: jest.fn(),
    set: jest.fn(),
    del: jest.fn(),
  };

  const queue = {
    add: jest.fn(),
    getJob: jest.fn(),
  };

  let service: CartService;

  const baseDto = {
    vendor_id: 'vendor-1',
    tenant_id: 'tenant-1',
    menu_item_id: 'item-1',
    quantity: 2,
  };

  const baseVendor = { id: 'vendor-1', accepts_orders: true, is_open: true };
  const baseItem = {
    id: 'item-1',
    vendor_id: 'vendor-1',
    base_price: 100,
    is_active: true,
    is_available: true,
  };

  const setAddItemHappyPath = () => {
    prisma.vendorProfile.findUnique.mockResolvedValue(baseVendor);
    prisma.vendorHoliday.findUnique.mockResolvedValue(null);
    prisma.menuItem.findUnique.mockResolvedValue(baseItem);
    prisma.itemAddon.findMany.mockResolvedValue([]);
    prisma.cartAbandonmentJob.findUnique.mockResolvedValue(null);
    queue.add.mockResolvedValue({ id: 'job-1' });
    prisma.cartAbandonmentJob.upsert.mockResolvedValue({});
  };

  const getErrorCode = (err: unknown): string | undefined => {
    const response = (err as { getResponse?: () => unknown }).getResponse?.() as {
      code?: string;
    };
    return response?.code;
  };

  beforeEach(() => {
    jest.clearAllMocks();
    prisma.vendorHoliday.findUnique.mockResolvedValue(null);
    service = new CartService(prisma as never, redis as never, queue as never);
  });

  describe('addItem', () => {
    it('throws NotFoundException with code VENDOR_NOT_FOUND when vendor does not exist', async () => {
      prisma.vendorProfile.findUnique.mockResolvedValue(null);

      await expect(service.addItem('user-1', baseDto)).rejects.toBeInstanceOf(NotFoundException);
      await service.addItem('user-1', baseDto).catch((err) => {
        expect(getErrorCode(err)).toBe('VENDOR_NOT_FOUND');
      });
    });

    it('throws BadRequestException with code VENDOR_NOT_ACCEPTING_ORDERS when vendor has accepts_orders = false', async () => {
      prisma.vendorProfile.findUnique.mockResolvedValue({ ...baseVendor, accepts_orders: false });

      await expect(service.addItem('user-1', baseDto)).rejects.toBeInstanceOf(BadRequestException);
      await service.addItem('user-1', baseDto).catch((err) => {
        expect(getErrorCode(err)).toBe('VENDOR_NOT_ACCEPTING_ORDERS');
      });
    });

    it('throws BadRequestException with code VENDOR_CLOSED when vendor has is_open = false', async () => {
      prisma.vendorProfile.findUnique.mockResolvedValue({ ...baseVendor, is_open: false });

      await expect(service.addItem('user-1', baseDto)).rejects.toBeInstanceOf(BadRequestException);
      await service.addItem('user-1', baseDto).catch((err) => {
        expect(getErrorCode(err)).toBe('VENDOR_CLOSED');
      });
    });

    it('throws NotFoundException with code ITEM_NOT_FOUND when menuItem.findUnique returns null', async () => {
      prisma.vendorProfile.findUnique.mockResolvedValue(baseVendor);
      prisma.vendorHoliday.findUnique.mockResolvedValue(null);
      prisma.menuItem.findUnique.mockResolvedValue(null);

      await expect(service.addItem('user-1', baseDto)).rejects.toBeInstanceOf(NotFoundException);
      await service.addItem('user-1', baseDto).catch((err) => {
        expect(getErrorCode(err)).toBe('ITEM_NOT_FOUND');
      });
    });

    it('throws BadRequestException with code ITEM_UNAVAILABLE when item has is_available = false', async () => {
      prisma.vendorProfile.findUnique.mockResolvedValue(baseVendor);
      prisma.vendorHoliday.findUnique.mockResolvedValue(null);
      prisma.menuItem.findUnique.mockResolvedValue({ ...baseItem, is_available: false });

      await expect(service.addItem('user-1', baseDto)).rejects.toBeInstanceOf(BadRequestException);
      await service.addItem('user-1', baseDto).catch((err) => {
        expect(getErrorCode(err)).toBe('ITEM_UNAVAILABLE');
      });
    });

    it('throws NotFoundException with code VARIANT_NOT_FOUND when variant_id is given but itemVariant.findUnique returns null', async () => {
      setAddItemHappyPath();
      prisma.menuItem.findUnique.mockResolvedValue(baseItem);
      prisma.itemVariant.findUnique.mockResolvedValue(null);

      await expect(
        service.addItem('user-1', { ...baseDto, variant_id: 'variant-1' }),
      ).rejects.toBeInstanceOf(NotFoundException);
      await service.addItem('user-1', { ...baseDto, variant_id: 'variant-1' }).catch((err) => {
        expect(getErrorCode(err)).toBe('VARIANT_NOT_FOUND');
      });
    });

    it('throws BadRequestException with code INVALID_ADDONS when addon_ids length does not match fetched addons count', async () => {
      setAddItemHappyPath();
      prisma.itemAddon.findMany.mockResolvedValue([{ id: 'a1', name: 'Cheese', price: 10 }]);

      await expect(
        service.addItem('user-1', { ...baseDto, addon_ids: ['a1', 'a2'] }),
      ).rejects.toBeInstanceOf(BadRequestException);
      await service
        .addItem('user-1', { ...baseDto, addon_ids: ['a1', 'a2'] })
        .catch((err) => {
          expect(getErrorCode(err)).toBe('INVALID_ADDONS');
        });
    });

    it('creates new CartSession, creates CartItem, refreshes abandonment job, and returns mapped shape', async () => {
      setAddItemHappyPath();
      prisma.cartSession.findFirst.mockResolvedValue(null);
      prisma.cartSession.create.mockResolvedValue({ id: 'cart-1' });
      prisma.cartItem.findFirst.mockResolvedValue(null);
      prisma.cartItem.create.mockResolvedValue({
        id: 'ci-1',
        item_id: 'item-1',
        variant_id: null,
        quantity: 2,
        unit_price: 100,
        subtotal: 200,
      });

      const result = await service.addItem('user-1', baseDto);

      expect(prisma.cartSession.create).toHaveBeenCalled();
      expect(prisma.cartItem.create).toHaveBeenCalled();
      expect(queue.add).toHaveBeenCalled();
      expect(result).toEqual({
        cart_item_id: 'ci-1',
        cart_id: 'cart-1',
        item_id: 'item-1',
        variant_id: null,
        quantity: 2,
        unit_price: 100,
        subtotal: 200,
      });
    });

    it('reuses existing ACTIVE session and increments quantity when same item + variant already exists', async () => {
      setAddItemHappyPath();
      prisma.cartSession.findFirst.mockResolvedValue({ id: 'cart-1' });
      prisma.cartItem.findFirst.mockResolvedValue({ id: 'ci-1', quantity: 2 });
      prisma.cartItem.update.mockResolvedValue({
        id: 'ci-1',
        item_id: 'item-1',
        variant_id: null,
        quantity: 4,
        unit_price: 100,
        subtotal: 400,
      });

      await service.addItem('user-1', baseDto);

      expect(prisma.cartSession.create).not.toHaveBeenCalled();
      expect(prisma.cartItem.update).toHaveBeenCalled();
      expect(prisma.cartItem.create).not.toHaveBeenCalled();
    });

    it('computes unit_price and subtotal using base_price + variant.price_delta when variant is provided', async () => {
      setAddItemHappyPath();
      prisma.itemVariant.findUnique.mockResolvedValue({
        id: 'variant-1',
        item_id: 'item-1',
        is_active: true,
        price_delta: 25,
      });
      prisma.cartSession.findFirst.mockResolvedValue({ id: 'cart-1' });
      prisma.cartItem.findFirst.mockResolvedValue(null);
      prisma.cartItem.create.mockResolvedValue({
        id: 'ci-1',
        item_id: 'item-1',
        variant_id: 'variant-1',
        quantity: 2,
        unit_price: 125,
        subtotal: 250,
      });

      await service.addItem('user-1', { ...baseDto, variant_id: 'variant-1' });

      expect(prisma.cartItem.create).toHaveBeenCalledWith(
        expect.objectContaining({
          data: expect.objectContaining({
            unit_price: 125,
            subtotal: 250,
          }),
        }),
      );
    });
  });

  describe('updateItem', () => {
    it('throws NotFoundException with code CART_ITEM_NOT_FOUND when cart item does not exist', async () => {
      prisma.cartItem.findUnique.mockResolvedValue(null);

      await expect(service.updateItem('user-1', 'ci-1', { quantity: 2 })).rejects.toBeInstanceOf(
        NotFoundException,
      );
      await service.updateItem('user-1', 'ci-1', { quantity: 2 }).catch((err) => {
        expect(getErrorCode(err)).toBe('CART_ITEM_NOT_FOUND');
      });
    });

    it('delegates to removeItem when dto.quantity === 0', async () => {
      prisma.cartItem.findUnique.mockResolvedValue({
        id: 'ci-1',
        user_id: 'user-1',
        cart_id: 'cart-1',
        vendor_id: 'vendor-1',
      });
      prisma.cartItem.delete.mockResolvedValue({});
      prisma.cartItem.count.mockResolvedValue(0);
      prisma.cartSession.update.mockResolvedValue({});
      prisma.cartAbandonmentJob.findUnique.mockResolvedValue({ user_id: 'user-1', bull_job_id: 'job-1' });
      const remove = { remove: jest.fn().mockResolvedValue(undefined) };
      queue.getJob.mockResolvedValue(remove);
      prisma.cartAbandonmentJob.delete.mockResolvedValue({});
      redis.del.mockResolvedValue(1);

      await service.updateItem('user-1', 'ci-1', { quantity: 0 });

      expect(prisma.cartItem.delete).toHaveBeenCalledWith({ where: { id: 'ci-1' } });
    });

    it('updates quantity and subtotal correctly on happy path', async () => {
      prisma.menuItem.findUnique.mockResolvedValue({ id: 'item-1', base_price: 100 });
      prisma.cartItem.findUnique.mockResolvedValue({
        id: 'ci-1',
        user_id: 'user-1',
        item_id: 'item-1',
        variant_id: null,
        quantity: 2,
        unit_price: 100,
        cart_id: 'cart-1',
        vendor_id: 'vendor-1',
        addons: null,
      });
      prisma.cartItem.update.mockResolvedValue({
        id: 'ci-1',
        quantity: 3,
        unit_price: 100,
        subtotal: 300,
      });
      prisma.cartAbandonmentJob.findUnique.mockResolvedValue(null);
      queue.add.mockResolvedValue({ id: 'job-2' });
      prisma.cartAbandonmentJob.upsert.mockResolvedValue({});

      await service.updateItem('user-1', 'ci-1', { quantity: 3 });

      expect(prisma.cartItem.update).toHaveBeenCalledWith(
        expect.objectContaining({
          data: expect.objectContaining({ quantity: 3, subtotal: 300 }),
        }),
      );
    });

    it('recomputes unit_price from base_price + variant.price_delta when variant changes', async () => {
      prisma.cartItem.findUnique.mockResolvedValue({
        id: 'ci-1',
        user_id: 'user-1',
        item_id: 'item-1',
        variant_id: 'old-variant',
        quantity: 1,
        unit_price: 100,
        cart_id: 'cart-1',
        vendor_id: 'vendor-1',
        addons: null,
      });
      prisma.menuItem.findUnique.mockResolvedValue({ id: 'item-1', base_price: 100 });
      prisma.itemVariant.findUnique.mockResolvedValue({
        id: 'new-variant',
        item_id: 'item-1',
        is_active: true,
        price_delta: 40,
      });
      prisma.cartItem.update.mockResolvedValue({ id: 'ci-1', quantity: 1, unit_price: 140, subtotal: 140 });
      prisma.cartAbandonmentJob.findUnique.mockResolvedValue(null);
      queue.add.mockResolvedValue({ id: 'job-3' });
      prisma.cartAbandonmentJob.upsert.mockResolvedValue({});

      await service.updateItem('user-1', 'ci-1', { variant_id: 'new-variant' });

      expect(prisma.cartItem.update).toHaveBeenCalledWith(
        expect.objectContaining({
          data: expect.objectContaining({ unit_price: 140, subtotal: 140 }),
        }),
      );
    });
  });

  describe('addItem with addons', () => {
    it('includes addon prices in unit_price and subtotal', async () => {
      setAddItemHappyPath();
      prisma.itemAddon.findMany.mockResolvedValue([
        { id: 'a1', name: 'Extra cheese', price: 30, item_id: 'item-1', is_active: true },
        { id: 'a2', name: 'Dip', price: 15, item_id: 'item-1', is_active: true },
      ]);
      prisma.cartSession.findFirst.mockResolvedValue({ id: 'cart-1' });
      prisma.cartItem.findFirst.mockResolvedValue(null);
      prisma.cartItem.create.mockResolvedValue({
        id: 'ci-1',
        item_id: 'item-1',
        variant_id: null,
        quantity: 2,
        unit_price: 145,
        subtotal: 290,
      });

      await service.addItem('user-1', { ...baseDto, addon_ids: ['a1', 'a2'] });

      expect(prisma.cartItem.create).toHaveBeenCalledWith(
        expect.objectContaining({
          data: expect.objectContaining({
            unit_price: 145,
            subtotal: 290,
            addons: expect.arrayContaining([
              expect.objectContaining({ id: 'a1', price: 30 }),
              expect.objectContaining({ id: 'a2', price: 15 }),
            ]),
          }),
        }),
      );
    });
  });

  describe('removeItem', () => {
    it('throws NotFoundException with code CART_ITEM_NOT_FOUND when item not found or belongs to different user', async () => {
      prisma.cartItem.findUnique.mockResolvedValue({ id: 'ci-1', user_id: 'another-user' });

      await expect(service.removeItem('user-1', 'ci-1')).rejects.toBeInstanceOf(NotFoundException);
      await service.removeItem('user-1', 'ci-1').catch((err) => {
        expect(getErrorCode(err)).toBe('CART_ITEM_NOT_FOUND');
      });
    });

    it("sets CartSession.status = 'EXPIRED' and deletes abandonment job when cart is empty", async () => {
      prisma.cartItem.findUnique.mockResolvedValue({
        id: 'ci-1',
        user_id: 'user-1',
        cart_id: 'cart-1',
        vendor_id: 'vendor-1',
      });
      prisma.cartItem.delete.mockResolvedValue({});
      prisma.cartItem.count.mockResolvedValue(0);
      prisma.cartSession.update.mockResolvedValue({});
      prisma.cartAbandonmentJob.findUnique.mockResolvedValue({ user_id: 'user-1', bull_job_id: 'job-1' });
      const remove = { remove: jest.fn().mockResolvedValue(undefined) };
      queue.getJob.mockResolvedValue(remove);
      prisma.cartAbandonmentJob.delete.mockResolvedValue({});
      redis.del.mockResolvedValue(1);

      await service.removeItem('user-1', 'ci-1');

      expect(prisma.cartSession.update).toHaveBeenCalledWith({ where: { id: 'cart-1' }, data: { status: 'EXPIRED' } });
      expect(prisma.cartAbandonmentJob.delete).toHaveBeenCalled();
      expect(redis.del).toHaveBeenCalledWith('cart:v2:user-1:vendor-1');
    });

    it('calls refreshAbandonmentJob (queue.add) when cart still has items', async () => {
      prisma.cartItem.findUnique.mockResolvedValue({
        id: 'ci-1',
        user_id: 'user-1',
        cart_id: 'cart-1',
        vendor_id: 'vendor-1',
      });
      prisma.cartItem.delete.mockResolvedValue({});
      prisma.cartItem.count.mockResolvedValue(2);
      prisma.cartAbandonmentJob.findUnique.mockResolvedValue(null);
      queue.add.mockResolvedValue({ id: 'job-2' });
      prisma.cartAbandonmentJob.upsert.mockResolvedValue({});

      await service.removeItem('user-1', 'ci-1');

      expect(queue.add).toHaveBeenCalled();
    });
  });

  describe('getCart', () => {
    it('returns parsed cached value immediately on Redis hit', async () => {
      redis.get.mockResolvedValue('{"cart_id":"cart-1","items":[]}');

      const result = await service.getCart('user-1', 'vendor-1', 'tenant-1');

      expect(result).toEqual({ cart_id: 'cart-1', items: [] });
      expect(redis.get).toHaveBeenCalledWith('cart:v2:user-1:vendor-1');
      expect(prisma.cartSession.findFirst).not.toHaveBeenCalled();
    });

    it('returns empty cart response when Redis miss and no active session found', async () => {
      redis.get.mockResolvedValue(null);
      prisma.cartSession.findFirst.mockResolvedValue(null);

      const result = await service.getCart('user-1', 'vendor-1', 'tenant-1');

      expect(result).toEqual({ cart_id: null, vendor_id: 'vendor-1', items: [], subtotal: 0, item_count: 0 });
      expect(redis.get).toHaveBeenCalledWith('cart:v2:user-1:vendor-1');
    });

    it('queries DB, caches with TTL 60, and returns mapped cart on Redis miss with active session', async () => {
      redis.get.mockResolvedValue(null);
      prisma.cartSession.findFirst.mockResolvedValue({
        id: 'cart-1',
        vendor_id: 'vendor-1',
        tenant_id: 'tenant-1',
        status: 'ACTIVE',
        vendor: { id: 'vendor-1', business_name: 'Test Kitchen' },
        items: [
          {
            id: 'ci-1',
            item_id: 'item-1',
            variant_id: null,
            quantity: 2,
            unit_price: 120,
            subtotal: 240,
            addons: [],
            notes: null,
            item: { id: 'item-1', name: 'Burger', image_url: 'img' },
            variant: null,
          },
        ],
      });

      const result = await service.getCart('user-1', 'vendor-1', 'tenant-1');

      expect(result.cart_id).toBe('cart-1');
      expect(result.subtotal).toBe(240);
      expect((result as { vendor_name?: string }).vendor_name).toBe('Test Kitchen');
      expect(redis.set).toHaveBeenCalledWith('cart:v2:user-1:vendor-1', JSON.stringify(result), 60);
    });
  });

  describe('getTaxRules', () => {
    it('returns cached value when Redis hit', async () => {
      redis.get.mockResolvedValue('[{"id":"t1"}]');

      const result = await service.getTaxRules('tenant-1');

      expect(result).toEqual([{ id: 't1' }]);
      expect(prisma.taxRule.findMany).not.toHaveBeenCalled();
    });

    it('queries DB, caches with TTL 3600, and maps rate to Number on Redis miss', async () => {
      redis.get.mockResolvedValue(null);
      prisma.taxRule.findMany.mockResolvedValue([
        { id: 'tax-1', category: 'FOOD', label: 'GST', rate: '5.5' },
      ]);

      const result = await service.getTaxRules('tenant-1');

      expect(result).toEqual([{ id: 'tax-1', category: 'FOOD', label: 'GST', rate: 5.5 }]);
      expect(redis.set).toHaveBeenCalledWith('tax_rules:tenant-1', JSON.stringify(result), 3600);
    });
  });

  describe('abandonCart', () => {
    it('throws NotFoundException with code CART_NOT_FOUND when no ACTIVE session exists', async () => {
      prisma.cartSession.findFirst.mockResolvedValue(null);

      await expect(service.abandonCart('user-1', 'vendor-1')).rejects.toBeInstanceOf(NotFoundException);
      await service.abandonCart('user-1', 'vendor-1').catch((err) => {
        expect(getErrorCode(err)).toBe('CART_NOT_FOUND');
      });
    });

    it('sets ABANDONED status, cancels Bull job, deletes abandonment row, and deletes Redis key on happy path', async () => {
      prisma.cartSession.findFirst.mockResolvedValue({ id: 'cart-1' });
      prisma.cartSession.update.mockResolvedValue({});
      prisma.cartAbandonmentJob.findUnique.mockResolvedValue({ user_id: 'user-1', bull_job_id: 'job-1' });
      const remove = { remove: jest.fn().mockResolvedValue(undefined) };
      queue.getJob.mockResolvedValue(remove);
      prisma.cartAbandonmentJob.delete.mockResolvedValue({});
      redis.del.mockResolvedValue(1);

      const result = await service.abandonCart('user-1', 'vendor-1');

      expect(prisma.cartSession.update).toHaveBeenCalledWith({ where: { id: 'cart-1' }, data: { status: 'ABANDONED' } });
      expect(queue.getJob).toHaveBeenCalledWith('job-1');
      expect(remove.remove).toHaveBeenCalled();
      expect(prisma.cartAbandonmentJob.delete).toHaveBeenCalledWith({ where: { user_id: 'user-1' } });
      expect(redis.del).toHaveBeenCalledWith('cart:v2:user-1:vendor-1');
      expect(result).toEqual({ success: true });
    });
  });
});
