import {
  Controller,
  Post,
  Get,
  Patch,
  Delete,
  Body,
  Query,
  UseGuards,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  ParseEnumPipe,
  ParseBoolPipe,
  BadRequestException,
} from '@nestjs/common';
import { AdminVendorService } from '../services/admin-vendor.service.js';
import { CreateVendorDto } from '../dto/create-vendor.dto.js';
import { CompleteVendorDto } from '../dto/complete-vendor.dto.js';
import { VendorStatusDto } from '../dto/vendor-status.dto.js';
import {
  CreateTenantVendorMappingDto,
  UpdateTenantVendorMappingDto,
} from '../dto/tenant-vendor-mapping.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';
import { CreateSlotDto } from '../../menu/dto/create-slot.dto.js';
import { UpdateSlotDto } from '../../menu/dto/update-slot.dto.js';

@Controller('admin')
@UseGuards(JwtAuthGuard, RolesGuard)
export class AdminVendorController {
  constructor(private adminVendor: AdminVendorService) {}

  private static readonly vendorStatusPipe = new ParseEnumPipe(
    {
      all: 'all',
      active: 'active',
      pending: 'pending',
      suspended: 'suspended',
    } as const,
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

  // EP-72
  @Get('tenants/:id/vendors')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  getTenantVendors(@Param('id', ParseUUIDPipe) tenantId: string) {
    return this.adminVendor.getTenantVendors(tenantId);
  }

  // EP-73
  @Get('tenants/:id/vendors/unassigned')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  getUnassignedVendors(@Param('id', ParseUUIDPipe) tenantId: string) {
    return this.adminVendor.getUnassignedVendors(tenantId);
  }

  // EP-74
  @Post('tenant-vendor-mapping')
  @HttpCode(HttpStatus.CREATED)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  createTenantVendorMapping(
    @Body() dto: CreateTenantVendorMappingDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminVendor.createTenantVendorMapping(dto, user.sub);
  }

  // EP-75 + EP-83
  @Patch('tenant-vendor-mapping/:id')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  updateTenantVendorMapping(
    @Param('id', ParseUUIDPipe) mappingId: string,
    @Body() dto: UpdateTenantVendorMappingDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminVendor.updateTenantVendorMapping(mappingId, dto, user.sub);
  }

  // EP-76
  @Delete('tenant-vendor-mapping/:id')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  deleteTenantVendorMapping(
    @Param('id', ParseUUIDPipe) mappingId: string,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminVendor.deleteTenantVendorMapping(mappingId, user.sub);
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
      throw new BadRequestException({
        code: 'VALIDATION_ERROR',
        message: 'action must be VERIFY or REJECT.',
      });
    }
    return this.adminVendor.verifyDocument(docId, user.sub, action);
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

  // EP-84 (platform-wide hide/unhide)
  @Patch('vendors/:id')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  setVendorActive(
    @Param('id', ParseUUIDPipe) vendorId: string,
    @Body('is_active', ParseBoolPipe) isActive: boolean,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminVendor.setVendorActive(vendorId, isActive, user.sub);
  }

  @Get('vendors/:vendorId/categories')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  getVendorCategories(@Param('vendorId', ParseUUIDPipe) vendorId: string) {
    return this.adminVendor.getVendorCategories(vendorId);
  }

  @Get('vendors/:vendorId/slots')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  getVendorSlots(@Param('vendorId', ParseUUIDPipe) vendorId: string) {
    return this.adminVendor.getVendorSlots(vendorId);
  }

  @Post('vendors/:vendorId/slots')
  @HttpCode(HttpStatus.CREATED)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  createVendorSlot(
    @Param('vendorId', ParseUUIDPipe) vendorId: string,
    @Body() dto: CreateSlotDto,
  ) {
    return this.adminVendor.createVendorSlot(vendorId, dto);
  }

  @Patch('vendors/:vendorId/slots/:slotId')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  updateVendorSlot(
    @Param('vendorId', ParseUUIDPipe) vendorId: string,
    @Param('slotId', ParseUUIDPipe) slotId: string,
    @Body() dto: UpdateSlotDto,
  ) {
    return this.adminVendor.updateVendorSlot(vendorId, slotId, dto);
  }

  @Delete('vendors/:vendorId/slots/:slotId')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  deleteVendorSlot(
    @Param('vendorId', ParseUUIDPipe) vendorId: string,
    @Param('slotId', ParseUUIDPipe) slotId: string,
  ) {
    return this.adminVendor.deleteVendorSlot(vendorId, slotId);
  }

  @Patch('vendors/:vendorId/slot-access')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  setVendorSlotAccess(
    @Param('vendorId', ParseUUIDPipe) vendorId: string,
    @Body() dto: { can_edit_slots: boolean },
  ) {
    return this.adminVendor.setVendorSlotAccess(vendorId, dto.can_edit_slots);
  }

  // ORD-15: GET /admin/vendors/:id/capacity
  @Get('vendors/:vendorId/capacity')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  getVendorCapacity(@Param('vendorId', ParseUUIDPipe) vendorId: string) {
    return this.adminVendor.getVendorCapacity(vendorId);
  }

  // ORD-15: PATCH /admin/vendors/:id/capacity
  @Patch('vendors/:vendorId/capacity')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  overrideCapacity(
    @Param('vendorId', ParseUUIDPipe) vendorId: string,
    @Body() dto: { accepts_orders?: boolean; max_parallel?: number },
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminVendor.overrideCapacity(vendorId, dto, user.sub);
  }

  // EP-79: Get menu curation items
  @Get('menu-curation')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  getMenuCuration(
    @Query('tenant_id', ParseUUIDPipe) tenantId: string,
    @Query('vendor_id', new ParseUUIDPipe({ optional: true })) vendorId?: string,
  ) {
    return this.adminVendor.getMenuCuration(tenantId, vendorId);
  }

  // EP-80: Update menu curation item
  @Patch('menu-curation/:id')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  updateMenuConstraint(
    @Param('id', ParseUUIDPipe) constraintId: string,
    @Body() dto: any,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminVendor.updateMenuConstraint(constraintId, dto, user.sub);
  }

  // EP-81: Create menu curation item
  @Post('menu-curation')
  @HttpCode(HttpStatus.CREATED)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  createMenuConstraint(
    @Body() dto: any,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.adminVendor.createMenuConstraint(dto, user.sub);
  }

}
