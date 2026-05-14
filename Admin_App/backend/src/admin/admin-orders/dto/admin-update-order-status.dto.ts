import { IsEnum, IsOptional, IsString, MinLength } from 'class-validator';
import { OrderStatus } from '@prisma/client';

export class AdminUpdateOrderStatusDto {
  @IsEnum(OrderStatus)
  status!: OrderStatus;

  @IsOptional()
  @IsString()
  @MinLength(3)
  reason?: string;
}

