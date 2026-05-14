import {
  Controller,
  Get,
  Post,
  Patch,
  Delete,
  Param,
  Body,
  Query,
  HttpCode,
  HttpStatus,
  UseGuards,
} from '@nestjs/common';
import { TenantsService } from './services/tenants.service.js';
import {
  IsUUID,
  IsOptional,
  IsString,
  MaxLength,
  IsInt,
  Min,
  IsBoolean,
} from 'class-validator';
import { JwtAuthGuard } from '../auth/guards/jwt.guard.js';
import { RolesGuard } from '../auth/guards/roles.guard.js';
import { Roles } from '../auth/decorators/roles.decorator.js';
import { Role } from '@prisma/client';

class ValidateTenantDto {
  @IsUUID()
  tenant_id: string;
}

class CreateTenantSiteDto {
  @IsString()
  @MaxLength(120)
  name: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  city?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  building?: string;

  @IsOptional()
  @IsString()
  @MaxLength(50)
  floor?: string;

  @IsOptional()
  @IsString()
  @MaxLength(255)
  address?: string;

  @IsOptional()
  @IsInt()
  @Min(0)
  display_order?: number;
}

class UpdateTenantSiteDto {
  @IsOptional()
  @IsString()
  @MaxLength(120)
  name?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  city?: string;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  building?: string;

  @IsOptional()
  @IsString()
  @MaxLength(50)
  floor?: string;

  @IsOptional()
  @IsString()
  @MaxLength(255)
  address?: string;

  @IsOptional()
  @IsInt()
  @Min(0)
  display_order?: number;

  @IsOptional()
  @IsBoolean()
  is_active?: boolean;
}

class UpdateTenantSettingsDto {
  @IsOptional()
  @IsBoolean()
  is_discovery_enabled?: boolean;

  @IsOptional()
  @IsInt()
  @Min(0)
  subsidy_per_meal?: number;

  @IsOptional()
  @IsString()
  subsidy_type?: string;

  @IsOptional()
  ordering_windows?: any[];

  @IsOptional()
  allowed_meal_types?: string[];
}

@Controller('tenants')
export class TenantsController {
  constructor(private service: TenantsService) {}

  // EP-35
  @Get()
  findAll(@Query('company_code') companyCode?: string) {
    return this.service.findAllActive(companyCode);
  }

  // EP-36
  @Get(':id/settings')
  getSettings(@Param('id') id: string) {
    return this.service.getSettings(id);
  }

  // EP-96
  @Get(':tenantId/sites')
  getSites(@Param('tenantId') tenantId: string) {
    return this.service.getTenantSites(tenantId);
  }

  // EP-37
  @Post('validate')
  @HttpCode(HttpStatus.OK)
  validate(@Body() body: ValidateTenantDto) {
    return this.service.validate(body.tenant_id);
  }
}

@Controller('admin/tenants')
@UseGuards(JwtAuthGuard, RolesGuard)
export class AdminTenantsController {
  constructor(private service: TenantsService) {}

  // EP-78
  @Patch(':tenantId/settings')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  updateSettings(
    @Param('tenantId') tenantId: string,
    @Body() dto: UpdateTenantSettingsDto,
  ) {
    return this.service.updateSettings(tenantId, dto);
  }

  // EP-99
  @Post(':tenantId/sites')
  @HttpCode(HttpStatus.CREATED)
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  createSite(
    @Param('tenantId') tenantId: string,
    @Body() dto: CreateTenantSiteDto,
  ) {
    return this.service.createTenantSite(tenantId, dto);
  }

  // EP-100
  @Patch(':tenantId/sites/:siteId')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  updateSite(
    @Param('tenantId') tenantId: string,
    @Param('siteId') siteId: string,
    @Body() dto: UpdateTenantSiteDto,
  ) {
    return this.service.updateTenantSite(tenantId, siteId, dto);
  }

  // EP-101
  @Delete(':tenantId/sites/:siteId')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  deleteSite(
    @Param('tenantId') tenantId: string,
    @Param('siteId') siteId: string,
  ) {
    return this.service.deactivateTenantSite(tenantId, siteId);
  }
}
