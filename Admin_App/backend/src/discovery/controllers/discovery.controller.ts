import {
  Controller,
  Get,
  Post,
  Param,
  Query,
  ParseIntPipe,
  ParseBoolPipe,
  ParseFloatPipe,
  DefaultValuePipe,
  UseGuards,
} from '@nestjs/common';
import { Role, FoodType } from '@prisma/client';
import { DiscoveryService } from '../services/discovery.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';

@Controller('discovery')
@UseGuards(JwtAuthGuard, RolesGuard)
export class DiscoveryController {
  constructor(private readonly discovery: DiscoveryService) {}

  // EP-50
  @Get('vendors')
  @Roles(Role.GUEST, Role.USER)
  getVendors(
    @Query('tenant_id') tenantId: string,
    @Query('site_id') siteId: string,
    @Query('food_type') foodType?: FoodType,
    @Query('is_open', new ParseBoolPipe({ optional: true })) isOpen?: boolean,
    @Query('sort_by') sortBy?: 'rating' | 'display_order',
    @Query('page', new DefaultValuePipe(1), ParseIntPipe) page?: number,
  ) {
    return this.discovery.getVendors(tenantId, siteId, {
      food_type: foodType,
      is_open: isOpen,
      sort_by: sortBy,
      page,
    });
  }

  // EP-51
  @Get('menu')
  @Roles(Role.GUEST, Role.USER)
  getMenu(
    @Query('vendor_profile_id') vendorId: string,
    @Query('tenant_id') tenantId: string,
  ) {
    return this.discovery.getMenu(vendorId, tenantId);
  }

  // EP-52
  @Get('search')
  @Roles(Role.GUEST, Role.USER)
  search(
    @Query('tenant_id') tenantId: string,
    @Query('q') q: string,
    @Query('site_id') siteId?: string,
    @Query('category_id') categoryId?: string,
    @Query('min_rating', new ParseFloatPipe({ optional: true }))
    minRating?: number,
    @Query('veg_only', new ParseBoolPipe({ optional: true })) vegOnly?: boolean,
    @Query('is_open', new ParseBoolPipe({ optional: true })) isOpen?: boolean,
    @Query('sort_by')
    sortBy?: 'price_asc' | 'price_desc' | 'low_calorie' | 'high_protein',
    @Query('page', new DefaultValuePipe(1), ParseIntPipe) page?: number,
  ) {
    return this.discovery.search(tenantId, q, {
      site_id: siteId,
      category_id: categoryId,
      min_rating: minRating,
      veg_only: vegOnly,
      is_open: isOpen,
      sort_by: sortBy,
      page,
    });
  }

  // EP-53
  @Get('items/:id')
  @Roles(Role.GUEST, Role.USER)
  getItem(@Param('id') id: string) {
    return this.discovery.getItem(id);
  }

  // EP-54
  @Get('recent-vendors')
  @Roles(Role.USER)
  getRecentVendors(
    @CurrentUser() user: JwtPayload,
    @Query('tenant_id') tenantId: string,
    @Query('limit', new DefaultValuePipe(5), ParseIntPipe) limit: number,
  ) {
    return this.discovery.getRecentVendors(user.sub, tenantId, limit);
  }

  // EP-55
  @Get('promotions')
  @Roles(Role.GUEST, Role.USER)
  getPromotions(
    @Query('tenant_id') tenantId: string,
    @Query('site_id') siteId?: string,
  ) {
    return this.discovery.getPromotions(tenantId, siteId);
  }

  // EP-56
  @Post('promotions/:promotion_id/click')
  @Roles(Role.GUEST, Role.USER)
  trackClick(
    @Param('promotion_id') promotionId: string,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.discovery.trackPromotionClick(promotionId, user.sub);
  }

  @Post('promotions/:promotion_id/impression')
  @Roles(Role.GUEST, Role.USER)
  trackImpression(
    @Param('promotion_id') promotionId: string,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.discovery.trackPromotionImpression(promotionId, user.sub);
  }

  // EP-95b
  @Get('default-tenant')
  @Roles(Role.GUEST, Role.USER)
  getDefaultTenant(@CurrentUser() user: JwtPayload) {
    return this.discovery.getDefaultTenant(user.sub);
  }
}

@Controller('tenants')
@UseGuards(JwtAuthGuard, RolesGuard)
export class SiteVendorController {
  constructor(private readonly discovery: DiscoveryService) {}

  // EP-97
  @Get(':tenantId/sites/:siteId/vendors')
  @Roles(Role.GUEST, Role.USER)
  getVendorsBySite(
    @Param('tenantId') tenantId: string,
    @Param('siteId') siteId: string,
    @CurrentUser() user: JwtPayload,
    @Query('food_type') foodType?: FoodType,
    @Query('is_open', new ParseBoolPipe({ optional: true })) isOpen?: boolean,
    @Query('sort_by') sortBy?: 'rating',
    @Query('page', new DefaultValuePipe(1), ParseIntPipe) page?: number,
  ) {
    return this.discovery.getSiteVendors(tenantId, siteId, user.role as Role, {
      food_type: foodType,
      is_open: isOpen,
      sort_by: sortBy,
      page,
    });
  }
}
