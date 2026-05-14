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
import { AdminOrderService } from '../services/admin-order.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { Role } from '@prisma/client';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';

@Controller('admin/orders')
@UseGuards(JwtAuthGuard, RolesGuard)
export class AdminOrderController {
  constructor(private readonly adminOrderService: AdminOrderService) {}

  @Get()
  @HttpCode(HttpStatus.OK)
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  listOrders(@Query() query: any) {
    return this.adminOrderService.listOrders(query);
  }

  @Get(':id')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  getOrderDetail(@Param('id', ParseUUIDPipe) id: string) {
    return this.adminOrderService.getOrderDetail(id);
  }

  @Patch(':id/status')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.SUPER_ADMIN)
  forceUpdateStatus(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: { status: string; reason: string },
    @CurrentUser() admin: JwtPayload,
  ) {
    return this.adminOrderService.forceUpdateStatus(id, dto.status, dto.reason, admin.sub);
  }

  @Post(':id/notes')
  @HttpCode(HttpStatus.CREATED)
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  addAdminNote(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: { note: string },
    @CurrentUser() admin: JwtPayload,
  ) {
    return this.adminOrderService.addAdminNote(id, dto.note, admin.sub);
  }

  @Post(':id/refund')
  @HttpCode(HttpStatus.CREATED)
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  forceRefund(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: { amount: number; reason: string },
    @CurrentUser() admin: JwtPayload,
  ) {
    return this.adminOrderService.forceRefund(id, dto.amount, dto.reason, admin.sub);
  }
}
