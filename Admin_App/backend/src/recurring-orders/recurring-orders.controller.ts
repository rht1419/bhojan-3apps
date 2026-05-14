import { Controller, Get, Post, Patch, Delete, Body, Param, UseGuards } from '@nestjs/common';
import { Role } from '@prisma/client';
import { RecurringOrdersService } from './recurring-orders.service.js';
import { CreateRecurringOrderDto } from './dto/create-recurring-order.dto.js';
import { UpdateRecurringOrderDto } from './dto/update-recurring-order.dto.js';
import { PauseRecurringOrderDto } from './dto/pause-recurring-order.dto.js';
import { JwtAuthGuard } from '../auth/guards/jwt.guard.js';
import { RolesGuard } from '../auth/guards/roles.guard.js';
import { CurrentUser } from '../auth/decorators/current-user.decorator.js';
import { Roles } from '../auth/decorators/roles.decorator.js';
import type { JwtPayload } from '../auth/services/jwt.service.js';

// EP-116 POST   /recurring-orders
// EP-117 GET    /recurring-orders
// EP-118 GET    /recurring-orders/:id
// EP-119 PATCH  /recurring-orders/:id
// EP-120 DELETE /recurring-orders/:id
// EP-121 PATCH  /recurring-orders/:id/pause
// EP-122 PATCH  /recurring-orders/:id/resume

@Controller('recurring-orders')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles(Role.USER, Role.GUEST)
export class RecurringOrdersController {
  constructor(private readonly recurringOrdersService: RecurringOrdersService) {}

  @Post()
  create(@CurrentUser() user: JwtPayload, @Body() dto: CreateRecurringOrderDto) {
    return this.recurringOrdersService.create(user.sub, dto);
  }

  @Get()
  list(@CurrentUser() user: JwtPayload) {
    return this.recurringOrdersService.list(user.sub);
  }

  @Get(':id')
  get(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.recurringOrdersService.get(user.sub, id);
  }

  @Patch(':id')
  update(@CurrentUser() user: JwtPayload, @Param('id') id: string, @Body() dto: UpdateRecurringOrderDto) {
    return this.recurringOrdersService.update(user.sub, id, dto);
  }

  @Delete(':id')
  cancel(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.recurringOrdersService.cancel(user.sub, id);
  }

  @Patch(':id/pause')
  pause(@CurrentUser() user: JwtPayload, @Param('id') id: string, @Body() dto: PauseRecurringOrderDto) {
    return this.recurringOrdersService.pause(user.sub, id, dto);
  }

  @Patch(':id/resume')
  resume(@CurrentUser() user: JwtPayload, @Param('id') id: string) {
    return this.recurringOrdersService.resume(user.sub, id);
  }
}
