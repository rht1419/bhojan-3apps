import { Controller, Get, Post, Patch, Delete, Body, Param } from '@nestjs/common';
import { RecurringOrdersService } from './recurring-orders.service.js';
import { CreateRecurringOrderDto } from './dto/create-recurring-order.dto.js';
import { UpdateRecurringOrderDto } from './dto/update-recurring-order.dto.js';
import { PauseRecurringOrderDto } from './dto/pause-recurring-order.dto.js';

// EP-116 POST   /recurring-orders
// EP-117 GET    /recurring-orders
// EP-118 GET    /recurring-orders/:id
// EP-119 PATCH  /recurring-orders/:id
// EP-120 DELETE /recurring-orders/:id
// EP-121 PATCH  /recurring-orders/:id/pause
// EP-122 PATCH  /recurring-orders/:id/resume

@Controller('recurring-orders')
export class RecurringOrdersController {
  constructor(private readonly recurringOrdersService: RecurringOrdersService) {}

  @Post()
  create(@Body() dto: CreateRecurringOrderDto) {
    return this.recurringOrdersService.create(dto);
  }

  @Get()
  list() {
    return this.recurringOrdersService.list();
  }

  @Get(':id')
  get(@Param('id') id: string) {
    return this.recurringOrdersService.get(id);
  }

  @Patch(':id')
  update(@Param('id') id: string, @Body() dto: UpdateRecurringOrderDto) {
    return this.recurringOrdersService.update(id, dto);
  }

  @Delete(':id')
  cancel(@Param('id') id: string) {
    return this.recurringOrdersService.cancel(id);
  }

  @Patch(':id/pause')
  pause(@Param('id') id: string, @Body() dto: PauseRecurringOrderDto) {
    return this.recurringOrdersService.pause(id, dto);
  }

  @Patch(':id/resume')
  resume(@Param('id') id: string) {
    return this.recurringOrdersService.resume(id);
  }
}
