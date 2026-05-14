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
import { ListVendorOrdersDto } from './dto/list-vendor-orders.dto.js';
import { VendorOrdersStatsDto } from './dto/vendor-orders-stats.dto.js';
import { UpdateOrderStatusDto } from './dto/update-order-status.dto.js';
import { EditVendorOrderDto } from './dto/edit-vendor-order.dto.js';
import { UpdateEtaDto } from './dto/update-eta.dto.js';
import { PriorityRespondDto } from './dto/priority-respond.dto.js';
import { BulkAcceptDto } from './dto/bulk-accept.dto.js';
import { BatchStatusDto } from './dto/batch-status.dto.js';

@Controller('vendor/orders')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorOrdersController {
  constructor(private readonly vendorOrdersService: VendorOrdersService) {}

  @Get('stats')
  getStats(@CurrentUser() user: JwtPayload, @Query() query: VendorOrdersStatsDto) {
    return this.vendorOrdersService.getStats(user, query.date);
  }

  @Get('batch-summary')
  getBatchSummary(@CurrentUser() user: JwtPayload) {
    return this.vendorOrdersService.getBatchSummary(user);
  }

  @Get('capacity-check')
  getCapacityCheck(@CurrentUser() user: JwtPayload) {
    return this.vendorOrdersService.getCapacityCheck(user);
  }

  @Get()
  listOrders(@CurrentUser() user: JwtPayload, @Query() query: ListVendorOrdersDto) {
    return this.vendorOrdersService.listOrders(user, query);
  }

  @Get(':id')
  getOrder(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.vendorOrdersService.getOrder(user, id);
  }

  @Patch(':id/status')
  updateStatus(@CurrentUser() user: JwtPayload, @Param('id') id: string, @Body() dto: UpdateOrderStatusDto) {
    return this.vendorOrdersService.updateStatus(user, id, dto);
  }

  @Patch(':id/edit')
  editOrder(@CurrentUser() user: JwtPayload, @Param('id') id: string, @Body() dto: EditVendorOrderDto) {
    return this.vendorOrdersService.editOrder(user, id, dto);
  }

  @Patch(':id/eta')
  updateEta(@CurrentUser() user: JwtPayload, @Param('id') id: string, @Body() dto: UpdateEtaDto) {
    return this.vendorOrdersService.updateEta(user, id, dto);
  }

  @Post(':id/priority')
  respondPriority(@CurrentUser() user: JwtPayload, @Param('id') id: string, @Body() dto: PriorityRespondDto) {
    return this.vendorOrdersService.respondPriority(user, id, dto);
  }

  @Patch(':id/rush')
  setRushFlag(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.vendorOrdersService.setRushFlag(user, id);
  }

  @Put('bulk-accept')
  bulkAccept(@CurrentUser() user: JwtPayload, @Body() dto: BulkAcceptDto) {
    return this.vendorOrdersService.bulkAccept(user, dto);
  }

  @Put('batch-status')
  batchStatus(@CurrentUser() user: JwtPayload, @Body() dto: BatchStatusDto) {
    return this.vendorOrdersService.batchStatus(user, dto);
  }
}
