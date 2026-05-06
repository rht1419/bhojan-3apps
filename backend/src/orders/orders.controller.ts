import { Controller, Get, Post, Patch, Body, Param, Query } from '@nestjs/common';
import { OrdersService } from './orders.service.js';
import { PlaceOrderDto } from './dto/place-order.dto.js';
import { EditOrderDto } from './dto/edit-order.dto.js';
import { CancelOrderDto } from './dto/cancel-order.dto.js';

// EP-108 POST  /orders
// EP-109 GET   /orders
// EP-110 GET   /orders/:id
// EP-111 PATCH /orders/:id/edit
// EP-112 PATCH /orders/:id/cancel
// EP-113 GET   /orders/:id/track
// EP-114 POST  /orders/:id/rate

@Controller('orders')
export class OrdersController {
  constructor(private readonly ordersService: OrdersService) {}

  @Post()
  placeOrder(@Body() dto: PlaceOrderDto) {
    return this.ordersService.placeOrder(dto);
  }

  @Get()
  listOrders(@Query() query: any) {
    return this.ordersService.listOrders(query);
  }

  @Get(':id')
  getOrder(@Param('id') id: string) {
    return this.ordersService.getOrder(id);
  }

  @Patch(':id/edit')
  editOrder(@Param('id') id: string, @Body() dto: EditOrderDto) {
    return this.ordersService.editOrder(id, dto);
  }

  @Patch(':id/cancel')
  cancelOrder(@Param('id') id: string, @Body() dto: CancelOrderDto) {
    return this.ordersService.cancelOrder(id, dto);
  }

  @Get(':id/track')
  trackOrder(@Param('id') id: string) {
    return this.ordersService.trackOrder(id);
  }

  @Post(':id/rate')
  rateOrder(@Param('id') id: string, @Body() dto: any) {
    return this.ordersService.rateOrder(id, dto);
  }
}
