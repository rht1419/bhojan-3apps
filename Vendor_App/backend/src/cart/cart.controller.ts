import { Controller, Get, Post, Patch, Delete, Body, Param, Query, UseGuards } from '@nestjs/common';
import { CartService } from './cart.service.js';
import { AddCartItemDto } from './dto/add-cart-item.dto.js';
import { UpdateCartItemDto } from './dto/update-cart-item.dto.js';
import { JwtAuthGuard } from '../auth/guards/jwt.guard.js';
import { RolesGuard } from '../auth/guards/roles.guard.js';
import { Roles } from '../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('cart')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.USER, Role.GUEST)
export class CartController {
  constructor(private readonly cartService: CartService) {}

  // EP-102
  @Post('items')
  addItem(@CurrentUser() user: JwtPayload, @Body() dto: AddCartItemDto) {
    return this.cartService.addItem(user.sub, dto);
  }

  // EP-103
  @Patch('items/:id')
  updateItem(@CurrentUser() user: JwtPayload, @Param('id') id: string, @Body() dto: UpdateCartItemDto) {
    return this.cartService.updateItem(user.sub, id, dto);
  }

  // EP-104
  @Delete('items/:id')
  removeItem(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.cartService.removeItem(user.sub, id);
  }

  // EP-105
  @Get()
  getCart(@CurrentUser() user: JwtPayload, @Query('vendor_id') vendorId: string, @Query('tenant_id') tenantId: string) {
    return this.cartService.getCart(user.sub, vendorId, tenantId);
  }

  // EP-106
  @Get('tax-rules')
  getTaxRules(@Query('tenant_id') tenantId: string, @Query('site_id') siteId?: string) {
    return this.cartService.getTaxRules(tenantId, siteId);
  }

  // EP-107
  @Delete()
  abandonCart(@CurrentUser() user: JwtPayload, @Query('vendor_id') vendorId: string) {
    return this.cartService.abandonCart(user.sub, vendorId);
  }
}
