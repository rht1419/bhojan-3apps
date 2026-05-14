import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseBoolPipe,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import {
  IsBoolean,
  IsEnum,
  IsISO8601,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  Min,
} from 'class-validator';
import { PromotionTargetType, Role } from '@prisma/client';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { AdminDiscoveryService } from '../services/admin-discovery.service.js';

class CreatePromotionDto {
  @IsUUID()
  tenant_id: string;

  @IsString()
  @MaxLength(120)
  title: string;

  @IsString()
  @MaxLength(500)
  image_url: string;

  @IsOptional()
  @IsString()
  @MaxLength(80)
  cta_text?: string;

  @IsEnum(PromotionTargetType)
  target_type: PromotionTargetType;

  @IsOptional()
  @IsUUID()
  target_id?: string;

  @IsISO8601()
  start_at: string;

  @IsISO8601()
  end_at: string;

  @IsOptional()
  @IsInt()
  @Min(0)
  display_order?: number;
}

class UpdatePromotionDto {
  @IsOptional()
  @IsString()
  @MaxLength(120)
  title?: string;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  image_url?: string;

  @IsOptional()
  @IsString()
  @MaxLength(80)
  cta_text?: string;

  @IsOptional()
  @IsEnum(PromotionTargetType)
  target_type?: PromotionTargetType;

  @IsOptional()
  @IsUUID()
  target_id?: string;

  @IsOptional()
  @IsISO8601()
  start_at?: string;

  @IsOptional()
  @IsISO8601()
  end_at?: string;

  @IsOptional()
  @IsInt()
  @Min(0)
  display_order?: number;

  @IsOptional()
  @IsBoolean()
  is_active?: boolean;
}

@Controller('admin/discovery')
@UseGuards(JwtAuthGuard, RolesGuard)
export class AdminDiscoveryController {
  constructor(private readonly service: AdminDiscoveryService) {}

  // EP-85
  @Get('promotions')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  listPromotions(
    @Query('tenant_id') tenantId: string,
    @Query('is_active', new ParseBoolPipe({ optional: true }))
    isActive?: boolean,
  ) {
    return this.service.listPromotions(tenantId, isActive);
  }

  // EP-86
  @Post('promotions')
  @HttpCode(HttpStatus.CREATED)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  createPromotion(
    @Body() dto: CreatePromotionDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.service.createPromotion(dto, user.sub);
  }

  // EP-87
  @Patch('promotions/:id')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  updatePromotion(
    @Param('id', ParseUUIDPipe) promotionId: string,
    @Body() dto: UpdatePromotionDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.service.updatePromotion(promotionId, dto, user.sub);
  }

  // EP-88
  @Delete('promotions/:id')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  deletePromotion(
    @Param('id', ParseUUIDPipe) promotionId: string,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.service.deletePromotion(promotionId, user.sub);
  }

  // EP-89
  @Get('promotions/:id/analytics')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.OPS_ADMIN, Role.SUPER_ADMIN)
  promotionAnalytics(@Param('id', ParseUUIDPipe) promotionId: string) {
    return this.service.getPromotionAnalytics(promotionId);
  }
}
