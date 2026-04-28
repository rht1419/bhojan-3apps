import { Controller, Post, Get, Body, Query, UseGuards, HttpCode, HttpStatus, Param, ParseUUIDPipe, ParseEnumPipe, BadRequestException } from '@nestjs/common';
import { AdminVendorService } from '../services/admin-vendor.service.js';
import { CreateVendorDto } from '../dto/create-vendor.dto.js';
import { CompleteVendorDto } from '../dto/complete-vendor.dto.js';
import { VendorStatusDto } from '../dto/vendor-status.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('admin')
@UseGuards(JwtAuthGuard, RolesGuard)
export class AdminVendorController {
  constructor(private adminVendor: AdminVendorService) {}

  private static readonly vendorStatusPipe = new ParseEnumPipe(
    { all: 'all', active: 'active', pending: 'pending', suspended: 'suspended' } as const,
    { optional: true },
  );

  // GET /admin/vendors?status=all|active|pending|suspended
  @Get('vendors')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  listVendors(
    @Query('status', AdminVendorController.vendorStatusPipe)
    status?: 'all' | 'active' | 'pending' | 'suspended',
  ) {
    return this.adminVendor.listVendors(status);
  }

  // EP-27
  @Post('vendors')
  @HttpCode(HttpStatus.CREATED)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  createVendor(@Body() dto: CreateVendorDto, @CurrentUser() user: JwtPayload) {
    return this.adminVendor.createVendor(dto, user.sub);
  }

  // POST /admin/vendors/:id/complete — complete a self-registered vendor
  @Post('vendors/:id/complete')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  completeVendor(
    @Param('id', ParseUUIDPipe) vendorId: string,
    @Body() dto: CompleteVendorDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminVendor.completeVendorRegistration(vendorId, dto, user.sub);
  }

  // EP-28
  @Post('vendors/:id/suspend')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  suspendVendor(
    @Param('id', ParseUUIDPipe) vendorId: string,
    @Body() dto: VendorStatusDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminVendor.suspendVendor(vendorId, dto.reason, user.sub);
  }

  // GET /admin/vendors/:id/documents — SUPER_ADMIN only
  @Get('vendors/:id/documents')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.SUPER_ADMIN)
  getVendorDocuments(@Param('id', ParseUUIDPipe) vendorId: string) {
    return this.adminVendor.getVendorDocuments(vendorId);
  }

  // POST /admin/vendors/:id/documents/:docId/verify
  @Post('vendors/:id/documents/:docId/verify')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.SUPER_ADMIN)
  verifyDocument(
    @Param('id', ParseUUIDPipe) _vendorId: string,
    @Param('docId', ParseUUIDPipe) docId: string,
    @Body('action') action: string,
    @CurrentUser() user: JwtPayload,
  ) {
    if (action !== 'VERIFY' && action !== 'REJECT') {
      throw new BadRequestException({ code: 'VALIDATION_ERROR', message: 'action must be VERIFY or REJECT.' });
    }
    return this.adminVendor.verifyDocument(docId, user.sub, action as 'VERIFY' | 'REJECT');
  }

  // EP-29
  @Post('vendors/:id/reactivate')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  reactivateVendor(
    @Param('id', ParseUUIDPipe) vendorId: string,
    @Body() dto: VendorStatusDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminVendor.reactivateVendor(vendorId, dto.reason, user.sub);
  }
}
