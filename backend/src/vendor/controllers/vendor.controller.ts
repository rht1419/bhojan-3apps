import { Controller, Post, Put, Body, Req, HttpCode, HttpStatus, UseGuards } from '@nestjs/common';
import type { Request } from 'express';
import { VendorService } from '../services/vendor.service.js';
import { VendorActivateDto } from '../dto/vendor-activate.dto.js';
import { VendorLoginDto } from '../dto/vendor-login.dto.js';
import { VendorProfileUpdateDto } from '../dto/vendor-profile-update.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('vendor/auth')
export class VendorController {
  constructor(private vendor: VendorService) {}

  // EP-17
  @Post('activate')
  @HttpCode(HttpStatus.OK)
  activate(@Body() dto: VendorActivateDto) {
    return this.vendor.activate(dto);
  }

  // EP-18
  @Post('login')
  @HttpCode(HttpStatus.OK)
  login(@Body() dto: VendorLoginDto, @Req() req: Request) {
    return this.vendor.login(dto, req.ip, req.headers['user-agent']);
  }

  // EP-19
  @Put('profile')
  @HttpCode(HttpStatus.OK)
  @UseGuards(JwtAuthGuard, RolesGuard)
  @Roles(Role.VENDOR)
  updateProfile(@CurrentUser() user: JwtPayload, @Body() dto: VendorProfileUpdateDto) {
    return this.vendor.updateProfile(user.sub, dto);
  }
}
