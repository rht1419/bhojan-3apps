import { IsBoolean, IsInt, IsJSON, IsOptional, Max, Min } from 'class-validator';

export class UpdateOrderLimitsDto {
  @IsOptional() @IsJSON() order_limits?: string;
  @IsOptional() @IsBoolean() accepts_bulk?: boolean;
  @IsOptional() @IsInt() @Min(1) @Max(200) max_bulk_qty_per_item?: number;
  @IsOptional() @IsBoolean() batch_mode_enabled?: boolean;
  @IsOptional() @IsBoolean() accepts_pre_orders?: boolean;
}
