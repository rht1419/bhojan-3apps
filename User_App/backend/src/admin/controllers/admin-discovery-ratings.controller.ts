import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Patch,
  Query,
  UseGuards,
} from '@nestjs/common';
import {
  IsBoolean,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
} from 'class-validator';
import { Role } from '@prisma/client';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { AdminDiscoveryRatingsService } from '../services/admin-discovery-ratings.service.js';

class ModerateRatingDto {
  @IsBoolean()
  is_hidden: boolean;

  @IsOptional()
  @IsString()
  @MaxLength(300)
  hidden_reason?: string;
}

class VendorRatingSummaryQueryDto {
  @IsUUID()
  vendor_id: string;
}

@Controller('admin/discovery/ratings')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
export class AdminDiscoveryRatingsController {
  constructor(private readonly ratings: AdminDiscoveryRatingsService) {}

  @Get()
  @HttpCode(HttpStatus.OK)
  list(
    @Query('tenant_id') tenantId?: string,
    @Query('hidden') hidden?: string,
  ) {
    const isHidden = hidden === 'true' ? true : hidden === 'false' ? false : undefined;
    return this.ratings.listAllRatings(tenantId, isHidden);
  }

  // EP-90
  @Get('flags')
  @HttpCode(HttpStatus.OK)
  getFlags() {
    return this.ratings.getFlaggedRatings();
  }

  // EP-91
  @Patch(':id/moderate')
  @HttpCode(HttpStatus.OK)
  moderate(
    @Param('id', ParseUUIDPipe) ratingId: string,
    @Body() dto: ModerateRatingDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.ratings.moderateRating(ratingId, dto.is_hidden, dto.hidden_reason, user.sub);
  }

  // EP-92
  @Get('summary')
  @HttpCode(HttpStatus.OK)
  summary(@Query() query: VendorRatingSummaryQueryDto) {
    return this.ratings.getVendorRatingSummary(query.vendor_id);
  }
}

