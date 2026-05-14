import {
  Controller,
  Get,
  Post,
  Patch,
  Delete,
  Body,
  Param,
  UseGuards,
  HttpCode,
  HttpStatus,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { VendorMenuService } from '../services/vendor-menu.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';
import { CreateCategoryDto } from '../dto/create-category.dto.js';
import { CreateMenuItemDto } from '../dto/create-menu-item.dto.js';
import { UpdateMenuItemDto } from '../dto/update-menu-item.dto.js';
import { ToggleAvailabilityDto } from '../dto/toggle-availability.dto.js';

@Controller('vendor/menu')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.VENDOR)
export class VendorMenuController {
  constructor(private readonly menuService: VendorMenuService) {}

  // EP-62 — GET /vendor/menu/categories
  @Get('categories')
  getCategories(@CurrentUser() user: JwtPayload) {
    return this.menuService.getCategories(user.sub);
  }

  // EP-63 — POST /vendor/menu/categories
  @Post('categories')
  @HttpCode(HttpStatus.CREATED)
  createCategory(@CurrentUser() user: JwtPayload, @Body() dto: CreateCategoryDto) {
    return this.menuService.createCategory(user.sub, dto);
  }

  // EP-61 — GET /vendor/menu/items
  @Get('items')
  getItems(@CurrentUser() user: JwtPayload) {
    return this.menuService.getItems(user.sub);
  }

  // EP-64 — POST /vendor/menu/items
  @Post('items')
  @HttpCode(HttpStatus.CREATED)
  createItem(@CurrentUser() user: JwtPayload, @Body() dto: CreateMenuItemDto) {
    return this.menuService.createItem(user.sub, dto);
  }

  // EP-65 — PATCH /vendor/menu/items/:id
  @Patch('items/:id')
  updateItem(
    @CurrentUser() user: JwtPayload,
    @Param('id') itemId: string,
    @Body() dto: UpdateMenuItemDto,
  ) {
    return this.menuService.updateItem(user.sub, itemId, dto);
  }

  // EP-66 — PATCH /vendor/menu/items/:id/availability
  @Patch('items/:id/availability')
  toggleAvailability(
    @CurrentUser() user: JwtPayload,
    @Param('id') itemId: string,
    @Body() dto: ToggleAvailabilityDto,
  ) {
    return this.menuService.toggleAvailability(user.sub, itemId, dto);
  }

  // EP-67 — DELETE /vendor/menu/items/:id
  @Delete('items/:id')
  @HttpCode(HttpStatus.OK)
  deleteItem(@CurrentUser() user: JwtPayload, @Param('id') itemId: string) {
    return this.menuService.deleteItem(user.sub, itemId);
  }

  // POST /vendor/menu/items/upload-image
  @Post('items/upload-image')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 5 * 1024 * 1024 } }))
  uploadImage(@CurrentUser() user: JwtPayload, @UploadedFile() file: any) {
    return this.menuService.uploadMenuImage(user.sub, file);
  }
}
