import { Controller, Get, Post, Patch, Delete, Body, Param, Query, UseGuards } from '@nestjs/common';
import { NotificationsService } from './notifications.service.js';
import { RegisterDeviceDto } from './dto/register-device.dto.js';
import { UpdateNotificationPrefDto } from './dto/update-notification-pref.dto.js';
import { JwtAuthGuard } from '../auth/guards/jwt.guard.js';
import { RolesGuard } from '../auth/guards/roles.guard.js';
import { Roles } from '../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('notifications')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.USER, Role.GUEST)
export class NotificationsController {
  constructor(private readonly notificationsService: NotificationsService) {}

  // EP-143
  @Post('register-device')
  registerDevice(@CurrentUser() user: JwtPayload, @Body() dto: RegisterDeviceDto) {
    return this.notificationsService.registerDevice(user.sub, dto);
  }

  // Logout / role-switch cleanup so this device stops receiving pushes
  // attributed to the previous user/shell.
  @Delete('register-device')
  unregisterDevice(
    @CurrentUser() user: JwtPayload,
    @Body() body: { fcm_token?: string },
  ) {
    return this.notificationsService.unregisterDevice(user.sub, body?.fcm_token ?? '');
  }

  // EP-144
  @Get()
  listNotifications(@CurrentUser() user: JwtPayload, @Query('cursor') cursor?: string, @Query('limit') limit?: string) {
    return this.notificationsService.listNotifications(user.sub, cursor, limit ? parseInt(limit) : undefined);
  }

  // EP-146 — must be before /:id routes
  @Patch('read-all')
  markAllRead(@CurrentUser() user: JwtPayload) {
    return this.notificationsService.markAllRead(user.sub);
  }

  @Delete('clear-all')
  clearAll(@CurrentUser() user: JwtPayload) {
    return this.notificationsService.clearAllNotifications(user.sub);
  }

  // unread count
  @Get('unread-count')
  unreadCount(@CurrentUser() user: JwtPayload) {
    return this.notificationsService.unreadCount(user.sub);
  }

  // preferences
  @Get('preferences')
  getPreferences(@CurrentUser() user: JwtPayload) {
    return this.notificationsService.getPreferences(user.sub);
  }

  @Patch('preferences')
  updatePreferences(@CurrentUser() user: JwtPayload, @Body() dto: UpdateNotificationPrefDto) {
    return this.notificationsService.updatePreferences(user.sub, dto);
  }

  // EP-145
  @Patch(':id/read')
  markRead(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.notificationsService.markRead(user.sub, id);
  }

  @Patch('broadcasts/:id/opened')
  markBroadcastOpened(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.notificationsService.trackBroadcastOpen(user.sub, id);
  }
}
