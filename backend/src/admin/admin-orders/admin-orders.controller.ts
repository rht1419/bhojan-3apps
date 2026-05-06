import { Controller, Get, Post, Patch, Body, Param, Query } from '@nestjs/common';
import { AdminOrdersService } from './admin-orders.service.js';

// EP-151 GET   /admin/orders
// EP-152 GET   /admin/orders/:id
// EP-153 PATCH /admin/orders/:id/status
// EP-154 PATCH /admin/orders/:id/assign-vendor
// EP-155 POST  /admin/orders/:id/refund
// EP-156 GET   /admin/orders/analytics

@Controller('admin/orders')
export class AdminOrdersController {
  constructor(private readonly adminOrdersService: AdminOrdersService) {}

  @Get('analytics')
  getAnalytics(@Query('from') from?: string, @Query('to') to?: string) {
    return this.adminOrdersService.getAnalytics(from, to);
  }

  @Get()
  listOrders(@Query() query: any) {
    return this.adminOrdersService.listOrders(query);
  }

  @Get(':id')
  getOrder(@Param('id') id: string) {
    return this.adminOrdersService.getOrder(id);
  }

  @Patch(':id/status')
  updateStatus(@Param('id') id: string, @Body() dto: any) {
    return this.adminOrdersService.updateStatus(id, dto);
  }

  @Patch(':id/assign-vendor')
  assignVendor(@Param('id') id: string, @Body() dto: any) {
    return this.adminOrdersService.assignVendor(id, dto);
  }

  @Post(':id/refund')
  issueRefund(@Param('id') id: string, @Body() dto: any) {
    return this.adminOrdersService.issueRefund(id, dto);
  }
}
