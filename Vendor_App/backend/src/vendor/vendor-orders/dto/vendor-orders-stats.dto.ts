import { IsDateString, IsOptional } from 'class-validator';

export class VendorOrdersStatsDto {
  @IsOptional()
  @IsDateString()
  date?: string;
}
