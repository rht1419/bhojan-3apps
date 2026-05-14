import { IsBoolean, IsISO8601, IsOptional } from 'class-validator';

export class UpdateCapacityDto {
  @IsOptional() @IsBoolean() accepts_orders?: boolean;
  @IsOptional() @IsBoolean() is_accepting_orders?: boolean;
  @IsOptional() @IsISO8601() pause_until?: string;
}
