import { Controller, Get, Post, Patch, Delete, Body, Param, Query, UseGuards } from '@nestjs/common';
import { CartService } from './cart.service.js';
import { AddCartItemDto } from './dto/add-cart-item.dto.js';
import { UpdateCartItemDto } from './dto/update-cart-item.dto.js';

// EP-102 POST   /cart/items
// EP-103 PATCH  /cart/items/:id
// EP-104 DELETE /cart/items/:id
// EP-105 GET    /cart
// EP-106 GET    /cart/tax-rules
// EP-107 DELETE /cart

@Controller('cart')
export class CartController {
  constructor(private readonly cartService: CartService) {}

  @Post('items')
  addItem(@Body() dto: AddCartItemDto) {
    return this.cartService.addItem(dto);
  }

  @Patch('items/:id')
  updateItem(@Param('id') id: string, @Body() dto: UpdateCartItemDto) {
    return this.cartService.updateItem(id, dto);
  }

  @Delete('items/:id')
  removeItem(@Param('id') id: string) {
    return this.cartService.removeItem(id);
  }

  @Get()
  getCart(@Query('vendor_id') vendorId: string, @Query('tenant_id') tenantId: string) {
    return this.cartService.getCart(vendorId, tenantId);
  }

  @Get('tax-rules')
  getTaxRules(@Query('tenant_id') tenantId: string, @Query('site_id') siteId?: string) {
    return this.cartService.getTaxRules(tenantId, siteId);
  }

  @Delete()
  abandonCart(@Query('vendor_id') vendorId: string) {
    return this.cartService.abandonCart(vendorId);
  }
}
