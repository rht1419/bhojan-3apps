import { IsBoolean, IsInt, IsJSON, IsOptional, IsISO8601, Max, Min } from 'class-validator';

export class UpdateOrderLimitsDto {
  @IsOptional() @IsJSON() order_limits?: string;
  @IsOptional() @IsInt() @Min(1) @Max(500) max_orders_per_hour?: number;
  @IsOptional() @IsInt() @Min(1) @Max(200) max_parallel_preparing?: number;
  @IsOptional() @IsBoolean() accepts_bulk?: boolean;
  @IsOptional() @IsInt() @Min(1) @Max(200) max_bulk_qty_per_item?: number;
  @IsOptional() @IsBoolean() batch_mode_enabled?: boolean;
  @IsOptional() @IsBoolean() accepts_pre_orders?: boolean;
  @IsOptional() @IsBoolean() is_accepting_orders?: boolean;
  @IsOptional() @IsISO8601() pause_until?: string;
}
