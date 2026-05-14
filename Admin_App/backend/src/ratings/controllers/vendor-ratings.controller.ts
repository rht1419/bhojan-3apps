import {
    Controller,
    Get,
    Query,
    HttpCode,
    HttpStatus,
    UseGuards,
} from '@nestjs/common';
import { RatingsService } from '../services/ratings.service.js';
import { VendorReviewsQueryDto } from '../dto/vendor-reviews-query.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('vendor/discovery/ratings')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorRatingsController {
    constructor(private ratings: RatingsService) { }

    // EP-71
    @Get('summary')
    @HttpCode(HttpStatus.OK)
    getVendorSummary(@CurrentUser() user: JwtPayload) {
        return this.ratings.getVendorSummary(user.sub);
    }

    // EP-71b
    @Get('reviews')
    @HttpCode(HttpStatus.OK)
    getVendorReviews(
        @CurrentUser() user: JwtPayload,
        @Query() query: VendorReviewsQueryDto,
    ) {
        return this.ratings.getVendorReviews(user.sub, query);
    }
}
