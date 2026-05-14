import { Controller, Get, Post, Delete, Body, Param, Query, UseGuards, ParseIntPipe, DefaultValuePipe } from '@nestjs/common'; 
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import { AdminBroadcastService } from './admin-broadcast.service.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { Role } from '@prisma/client';
import { CreateBroadcastDto } from './dto/create-broadcast.dto.js';

@Controller('admin/notifications')
@UseGuards(JwtAuthGuard, RolesGuard)
export class AdminBroadcastController {
  constructor(private readonly adminBroadcastService: AdminBroadcastService) {}

  // EP-157 POST /admin/notifications/broadcast
  @Post('broadcast')
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  sendBroadcast(@Body() dto: CreateBroadcastDto, @CurrentUser() user: any) {
    const adminId = user.sub;
    return this.adminBroadcastService.sendBroadcast(dto, adminId);
  }

  // EP-158 GET /admin/notifications/broadcasts
  @Get('broadcasts')
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  listBroadcasts(
    @Query('status') status?: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
    @Query('page', new DefaultValuePipe(1), ParseIntPipe) page?: number,
    @Query('limit', new DefaultValuePipe(50), ParseIntPipe) limit?: number,
  ) {
    return this.adminBroadcastService.listBroadcasts({ status, from, to, page, limit });
  }

  // EP-159 GET /admin/notifications/broadcasts/:id/report
  @Get('broadcasts/:id/report')
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  getBroadcastStats(@Param('id') id: string) {
    return this.adminBroadcastService.getBroadcastStats(id);
  }

  @Get('target-count')
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  getTargetCount(
    @Query('type') type: string,
    @Query('tenant_id') tenant_id?: string,
    @Query('vendor_id') vendor_id?: string,
    @Query('role') role?: string,
    @Query('channels') channels?: string,
  ) {
    const channelList = channels?.split(',').map(c => c.trim()) || ['PUSH'];
    return this.adminBroadcastService.getTargetCount({ type, tenant_id, vendor_id, role, channels: channelList });
  }
  
  @Delete('broadcast/:id')
  @Roles(Role.SUPER_ADMIN, Role.OPS_ADMIN)
  deleteBroadcast(@Param('id') id: string) {
    return this.adminBroadcastService.deleteBroadcast(id);
  }
}
