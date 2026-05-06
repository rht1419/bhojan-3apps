import { Controller, Get, Post, Body, Param } from '@nestjs/common';
import { AdminBroadcastService } from './admin-broadcast.service.js';

// EP-157 POST /admin/broadcast
// EP-158 GET  /admin/broadcast
// EP-159 GET  /admin/broadcast/:id/stats

@Controller('admin/broadcast')
export class AdminBroadcastController {
  constructor(private readonly adminBroadcastService: AdminBroadcastService) {}

  @Post()
  sendBroadcast(@Body() dto: any) {
    return this.adminBroadcastService.sendBroadcast(dto);
  }

  @Get()
  listBroadcasts() {
    return this.adminBroadcastService.listBroadcasts();
  }

  @Get(':id/stats')
  getBroadcastStats(@Param('id') id: string) {
    return this.adminBroadcastService.getBroadcastStats(id);
  }
}
