import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { AddCartItemDto } from './dto/add-cart-item.dto.js';
import { UpdateCartItemDto } from './dto/update-cart-item.dto.js';

@Injectable()
export class CartService {
  constructor(private readonly prisma: PrismaService) {}

  async addItem(dto: AddCartItemDto) {
    // TODO: implement EP-102
    // 1. Validate item availability + vendor open
    // 2. Upsert CartSession (ACTIVE)
    // 3. Upsert CartItem with price snapshot
    // 4. Cancel + recreate BullMQ cart-abandonment job
    // 5. Invalidate Redis cart:{user_id}:{vendor_id}
  }

  async updateItem(cartItemId: string, dto: UpdateCartItemDto) {
    // TODO: implement EP-103
    // If quantity = 0 → call removeItem
  }

  async removeItem(cartItemId: string) {
    // TODO: implement EP-104
    // If cart empty → mark CartSession EXPIRED, cancel abandonment job
  }

  async getCart(vendorId: string, tenantId: string) {
    // TODO: implement EP-105
    // Redis cache: cart:{user_id}:{vendor_id} TTL 60s
  }

  async getTaxRules(tenantId: string, siteId?: string) {
    // TODO: implement EP-106
    // Redis cache: tax_rules:{tenant_id} TTL 3600s
  }

  async abandonCart(vendorId: string) {
    // TODO: implement EP-107
    // Mark CartSession ABANDONED, cancel BullMQ job via bull_job_id
  }
}
