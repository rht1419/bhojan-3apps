import {
    Controller,
    Get,
    Post,
    Put,
    Body,
    Param,
    HttpCode,
    HttpStatus,
    UseGuards,
    ParseUUIDPipe,
} from '@nestjs/common';
import { RatingsService } from '../services/ratings.service.js';
import { CreateRatingDto } from '../dto/create-rating.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('orders')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.USER, Role.GUEST)
export class RatingsController {
    constructor(private ratings: RatingsService) { }

    // EP-70 — must be declared BEFORE ':order_id' routes to avoid param collision
    @Get('ratings/me')
    @HttpCode(HttpStatus.OK)
    listMyRatings(@CurrentUser() user: JwtPayload) {
        return this.ratings.listMyRatings(user.sub);
    }

    // EP-68
    @Post(':order_id/ratings')
    @HttpCode(HttpStatus.CREATED)
    submitRating(
        @CurrentUser() user: JwtPayload,
        @Param('order_id', ParseUUIDPipe) orderId: string,
        @Body() dto: CreateRatingDto,
    ) {
        return this.ratings.submitRating(user.sub, orderId, dto);
    }

    // EP-69
    @Put(':order_id/ratings')
    @HttpCode(HttpStatus.OK)
    editRating(
        @CurrentUser() user: JwtPayload,
        @Param('order_id', ParseUUIDPipe) orderId: string,
        @Body() dto: CreateRatingDto,
    ) {
        return this.ratings.editRating(user.sub, orderId, dto);
    }
}
