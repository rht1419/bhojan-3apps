import { Controller, Get, Post, Patch, Body, Param, Query, UseGuards } from '@nestjs/common';
import { OrdersService } from './orders.service.js';
import { PlaceOrderDto } from './dto/place-order.dto.js';
import { EditOrderDto } from './dto/edit-order.dto.js';
import { CancelOrderDto } from './dto/cancel-order.dto.js';
import { RateOrderDto } from './dto/rate-order.dto.js';
import { JwtAuthGuard } from '../auth/guards/jwt.guard.js';
import { RolesGuard } from '../auth/guards/roles.guard.js';
import { Roles } from '../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

// EP-108 POST  /orders
// EP-109 GET   /orders
// EP-110 GET   /orders/:id
// EP-111 PATCH /orders/:id/edit
// EP-112 PATCH /orders/:id/cancel
// EP-113 GET   /orders/:id/track
// EP-114 POST  /orders/:id/rate

@Controller('orders')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.USER, Role.GUEST)
export class OrdersController {
  constructor(private readonly ordersService: OrdersService) {}

  @Post()
  placeOrder(@CurrentUser() user: JwtPayload, @Body() dto: PlaceOrderDto) {
    console.log('DEBUG: OrdersController - Received order payload:', JSON.stringify(dto, null, 2));
    console.log('DEBUG: OrdersController - User ID:', user.sub);
    return this.ordersService.placeOrder(user.sub, dto);
  }

  @Get()
  listOrders(@CurrentUser() user: JwtPayload, @Query() query: any) {
    return this.ordersService.listOrders(user.sub, query);
  }

  @Get(':id')
  getOrder(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.ordersService.getOrder(user.sub, id);
  }

  @Patch(':id/edit')
  editOrder(@CurrentUser() user: JwtPayload, @Param('id') id: string, @Body() dto: EditOrderDto) {
    return this.ordersService.editOrder(user.sub, id, dto);
  }

  @Patch(':id/cancel')
  cancelOrder(@CurrentUser() user: JwtPayload, @Param('id') id: string, @Body() dto: CancelOrderDto) {
    return this.ordersService.cancelOrder(user.sub, id, dto);
  }

  @Get(':id/track')
  trackOrder(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.ordersService.trackOrder(user.sub, id);
  }

  @Post(':id/rate')
  rateOrder(@CurrentUser() user: JwtPayload, @Param('id') id: string, @Body() dto: RateOrderDto) {
    return this.ordersService.rateOrder(user.sub, id, dto);
  }
}
