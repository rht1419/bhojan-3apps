import {
    Controller,
    Get,
    Post,
    Delete,
    Body,
    Param,
    HttpCode,
    HttpStatus,
    UseGuards,
    ParseUUIDPipe,
} from '@nestjs/common';
import { FavouritesService } from '../services/favourites.service.js';
import { CreateFavouriteDto } from '../dto/create-favourite.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('discovery/favourites')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.USER, Role.GUEST)
export class FavouritesController {
    constructor(private favourites: FavouritesService) { }

    // EP-58
    @Get('vendors')
    @HttpCode(HttpStatus.OK)
    listFavouriteVendors(@CurrentUser() user: JwtPayload) {
        return this.favourites.listFavouriteVendors(user.sub);
    }

    // EP-59
    @Post('vendors')
    @HttpCode(HttpStatus.CREATED)
    addFavourite(
        @CurrentUser() user: JwtPayload,
        @Body() dto: CreateFavouriteDto,
    ) {
        return this.favourites.addFavourite(user.sub, dto);
    }

    // EP-60
    @Delete('vendors/:vendor_id')
    @HttpCode(HttpStatus.OK)
    removeFavourite(
        @CurrentUser() user: JwtPayload,
        @Param('vendor_id', ParseUUIDPipe) vendorId: string,
    ) {
        return this.favourites.removeFavourite(user.sub, vendorId);
    }
}