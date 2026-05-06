import { IsBoolean } from 'class-validator';

export class UpdateCapacityDto {
  @IsBoolean() accepts_orders: boolean;
}
