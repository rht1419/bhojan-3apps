import { Controller, Get, Post, Put, Patch, Body, Param, Query, UseGuards } from '@nestjs/common';
import { VendorOrdersService } from './vendor-orders.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

// EP-123 GET  /vendor/orders
// EP-124 GET  /vendor/orders/:id
// EP-125 PATCH /vendor/orders/:id/status
// EP-126 PATCH /vendor/orders/:id/edit
// EP-127 PATCH /vendor/orders/:id/eta
// EP-128 POST  /vendor/orders/:id/priority
// EP-129 PUT   /vendor/orders/bulk-accept
// EP-130 GET   /vendor/orders/batch-summary
// EP-131 PUT   /vendor/orders/batch-status
// EP-132 GET   /vendor/orders/stats
// EP-137 GET   /vendor/orders/capacity-check

@Controller('vendor/orders')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorOrdersController {
  constructor(private readonly vendorOrdersService: VendorOrdersService) {}

  @Get('stats')
  getStats(@Query('date') date?: string) {
    return this.vendorOrdersService.getStats(date);
  }

  @Get('batch-summary')
  getBatchSummary() {
    return this.vendorOrdersService.getBatchSummary();
  }

  @Get('capacity-check')
  getCapacityCheck(@CurrentUser() user: JwtPayload) {
    return this.vendorOrdersService.getCapacityCheck(user.sub);
  }

  @Get()
  listOrders(@Query() query: any) {
    return this.vendorOrdersService.listOrders(query);
  }

  @Get(':id')
  getOrder(@Param('id') id: string) {
    return this.vendorOrdersService.getOrder(id);
  }

  @Patch(':id/status')
  updateStatus(@Param('id') id: string, @Body() dto: any) {
    return this.vendorOrdersService.updateStatus(id, dto);
  }

  @Patch(':id/edit')
  editOrder(@Param('id') id: string, @Body() dto: any) {
    return this.vendorOrdersService.editOrder(id, dto);
  }

  @Patch(':id/eta')
  updateEta(@Param('id') id: string, @Body() dto: any) {
    return this.vendorOrdersService.updateEta(id, dto);
  }

  @Post(':id/priority')
  respondPriority(@Param('id') id: string, @Body() dto: any) {
    return this.vendorOrdersService.respondPriority(id, dto);
  }

  @Put('bulk-accept')
  bulkAccept(@Body() dto: any) {
    return this.vendorOrdersService.bulkAccept(dto);
  }

  @Put('batch-status')
  batchStatus(@Body() dto: any) {
    return this.vendorOrdersService.batchStatus(dto);
  }
}
