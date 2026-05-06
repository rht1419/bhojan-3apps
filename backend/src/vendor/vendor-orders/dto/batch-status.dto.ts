import { ArrayMinSize, IsArray, IsEnum, IsNotEmpty, IsUUID } from 'class-validator';
import { OrderStatus } from '@prisma/client';

export class BatchStatusDto {
  @IsUUID()
  @IsNotEmpty()
  item_id: string;

  @IsArray()
  @ArrayMinSize(1)
  @IsUUID('4', { each: true })
  order_ids: string[];

  @IsEnum(OrderStatus)
  @IsNotEmpty()
  status: OrderStatus;
}
