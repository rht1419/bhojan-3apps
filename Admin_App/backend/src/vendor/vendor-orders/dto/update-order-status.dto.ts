import { IsEnum, IsInt, IsOptional, IsString, Min } from 'class-validator';
import { OrderStatus } from '@prisma/client';

export class UpdateOrderStatusDto {
  @IsEnum(OrderStatus)
  status: OrderStatus;

  @IsOptional()
  @IsInt()
  @Min(1)
  eta_mins?: number;

  @IsOptional()
  @IsString()
  reason?: string;
}
