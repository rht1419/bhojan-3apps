import { IsBoolean, IsInt, IsOptional, Max, Min } from 'class-validator';

export class UpdateVendorNotificationPrefDto {
  @IsOptional() @IsBoolean() sound_enabled?: boolean;
  @IsOptional() @IsInt() @Min(0) @Max(100) volume_level?: number;
  @IsOptional() @IsInt() @Min(10) @Max(300) repeat_interval_seconds?: number;
  @IsOptional() @IsBoolean() new_order?: boolean;
  @IsOptional() @IsBoolean() order_cancelled?: boolean;
  @IsOptional() @IsBoolean() order_ready?: boolean;
  @IsOptional() @IsBoolean() low_stock?: boolean;
  @IsOptional() @IsBoolean() daily_summary?: boolean;
  @IsOptional() @IsBoolean() push_enabled?: boolean;
}
