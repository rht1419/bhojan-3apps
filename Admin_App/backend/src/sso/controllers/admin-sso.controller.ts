import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { Role } from '@prisma/client';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { SsoConfigService } from '../services/sso-config.service.js';
import { CreateSsoConfigDto } from '../dto/create-sso-config.dto.js';
import { UpdateSsoConfigDto } from '../dto/update-sso-config.dto.js';

@Controller('admin/sso')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.SUPER_ADMIN)
export class AdminSsoController {
  constructor(private readonly ssoConfig: SsoConfigService) {}

  @Post('config')
  @HttpCode(HttpStatus.CREATED)
  createConfig(@Body() dto: CreateSsoConfigDto, @CurrentUser() user: JwtPayload) {
    return this.ssoConfig.create(dto, user.sub);
  }

  @Get('config/:tenant_id')
  getConfig(@Param('tenant_id', ParseUUIDPipe) tenantId: string) {
    return this.ssoConfig.findByTenant(tenantId);
  }

  @Patch('config/:tenant_id')
  updateConfig(
    @Param('tenant_id', ParseUUIDPipe) tenantId: string,
    @Body() dto: UpdateSsoConfigDto,
    @CurrentUser() user: JwtPayload,
  ) {
    return this.ssoConfig.update(tenantId, dto, user.sub);
  }

  @Delete('config/:tenant_id')
  disableConfig(@Param('tenant_id', ParseUUIDPipe) tenantId: string, @CurrentUser() user: JwtPayload) {
    return this.ssoConfig.disable(tenantId, user.sub);
  }

  @Get('deactivations')
  listDeactivations(@Query('tenant_id') tenantId?: string) {
    return this.ssoConfig.listDeactivations(tenantId);
  }
}
