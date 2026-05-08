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
} from '@nestjs/common';
import { AdminOrdersService } from './admin-orders.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { Role } from '@prisma/client';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';

@Controller('admin/orders')
@UseGuards(JwtAuthGuard, RolesGuard)
export class AdminOrdersController {
  constructor(private readonly adminOrdersService: AdminOrdersService) {}

  @Get('analytics')
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  getAnalytics(@Query('from') from?: string, @Query('to') to?: string) {
    return this.adminOrdersService.getAnalytics(from, to);
  }

  @Get()
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  listOrders(@Query() query: any) {
    return this.adminOrdersService.listOrders(query);
  }

  @Get(':id')
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  getOrder(@Param('id', ParseUUIDPipe) id: string) {
    return this.adminOrdersService.getOrder(id);
  }

  @Patch(':id/status')
  @Roles(Role.SUPER_ADMIN)
  updateStatus(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: { status: string; reason: string },
    @CurrentUser() admin: JwtPayload,
  ) {
    return this.adminOrdersService.updateStatus(id, dto, admin.sub);
  }

  @Patch(':id/assign-vendor')
  @Roles(Role.SUPER_ADMIN)
  assignVendor(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: { vendor_id: string },
  ) {
    return this.adminOrdersService.assignVendor(id, dto);
  }

  @Post(':id/refund')
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  issueRefund(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: { amount: number; reason: string },
    @CurrentUser() admin: JwtPayload,
  ) {
    return this.adminOrdersService.issueRefund(id, dto, admin.sub);
  }

  @Post(':id/notes')
  @HttpCode(HttpStatus.CREATED)
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  addAdminNote(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: { note: string },
    @CurrentUser() admin: JwtPayload,
  ) {
    return this.adminOrdersService.addAdminNote(id, dto.note, admin.sub);
  }
}
