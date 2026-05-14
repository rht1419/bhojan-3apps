import {
  Controller,
  Get,
  Post,
  Patch,
  Body,
  Param,
  Query,
  UseGuards,
  HttpCode,
  HttpStatus,
  ParseUUIDPipe,
  Delete,
} from '@nestjs/common';
import { AdminOrdersService } from './admin-orders.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';
import { AdminUpdateOrderStatusDto } from './dto/admin-update-order-status.dto.js';
import { AdminAssignVendorDto } from './dto/admin-assign-vendor.dto.js';
import { AdminIssueRefundDto } from './dto/admin-issue-refund.dto.js';

// EP-151 GET   /admin/orders
// EP-152 GET   /admin/orders/:id
// EP-153 PATCH /admin/orders/:id/status
// EP-154 PATCH /admin/orders/:id/assign-vendor
// EP-155 POST  /admin/orders/:id/refund
// EP-156 POST  /admin/orders/:id/notes (Added by Antigravity)
// EP-160 GET   /admin/orders/analytics

@Controller('admin/orders')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
export class AdminOrdersController {
  constructor(private readonly adminOrdersService: AdminOrdersService) {}

  @Get('export')
  exportOrders(@Query() query: any) {
    return this.adminOrdersService.exportOrders(query);
  }

  @Get('analytics')
  getAnalytics(@Query('from') from?: string, @Query('to') to?: string) {
    return this.adminOrdersService.getAnalytics(from, to);
  }

  @Get()
  listOrders(@Query() query: any) {
    return this.adminOrdersService.listOrders(query);
  }

  @Get(':id')
  getOrder(@Param('id', ParseUUIDPipe) id: string) {
    return this.adminOrdersService.getOrder(id);
  }

  @Patch(':id/status')
  @Roles(Role.SUPER_ADMIN)
  updateStatus(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: AdminUpdateOrderStatusDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminOrdersService.updateStatus(id, dto, user);
  }

  @Patch(':id/assign-vendor')
  @Roles(Role.SUPER_ADMIN)
  assignVendor(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: AdminAssignVendorDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminOrdersService.assignVendor(id, dto, user);
  }

  @Post(':id/refund')
  issueRefund(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: AdminIssueRefundDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminOrdersService.issueRefund(id, dto, user);
  }

  @Post(':id/notes')
  @HttpCode(HttpStatus.CREATED)
  addAdminNote(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: { note: string },
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminOrdersService.addAdminNote(id, dto.note, user.sub);
  }

  @Delete('notes/:noteId')
  @HttpCode(HttpStatus.OK)
  deleteAdminNote(@Param('noteId', ParseUUIDPipe) noteId: string) {
    return this.adminOrdersService.deleteAdminNote(noteId);
  }
}
