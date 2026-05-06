import { Controller, Get, Post, Patch, Body, Param, Query } from '@nestjs/common';
import { NotificationsService } from './notifications.service.js';

// EP-143 POST  /notifications/register-device
// EP-144 GET   /notifications
// EP-145 PATCH /notifications/:id/read
// EP-146 PATCH /notifications/read-all
// EP-147 GET   /notifications/unread-count

@Controller('notifications')
export class NotificationsController {
  constructor(private readonly notificationsService: NotificationsService) {}

  @Post('register-device')
  registerDevice(@Body() dto: any) {
    return this.notificationsService.registerDevice(dto);
  }

  @Get()
  listNotifications(@Query('cursor') cursor?: string, @Query('limit') limit?: string) {
    return this.notificationsService.listNotifications(cursor, limit ? parseInt(limit) : undefined);
  }

  @Patch('read-all')
  markAllRead() {
    return this.notificationsService.markAllRead();
  }

  @Patch(':id/read')
  markRead(@Param('id') id: string) {
    return this.notificationsService.markRead(id);
  }

  @Get('unread-count')
  unreadCount() {
    return this.notificationsService.unreadCount();
  }
}
