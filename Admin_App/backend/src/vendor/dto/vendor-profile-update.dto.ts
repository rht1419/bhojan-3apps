import { IsOptional, IsString, IsBoolean, IsUrl } from 'class-validator';

// NOTE: operating_hours removed from schema — schedules are managed via Module 2 VendorSchedule endpoints
export class VendorProfileUpdateDto {
  @IsOptional()
  @IsString()
  business_name?: string;

  @IsOptional()
  @IsString()
  description?: string;

  @IsOptional()
  @IsString()
  cuisine?: string;

  @IsOptional()
  @IsString()
  category?: string;

  @IsOptional()
  @IsUrl()
  logo_url?: string;

  @IsOptional()
  @IsUrl()
  banner_url?: string;

  @IsOptional()
  @IsBoolean()
  accepts_orders?: boolean;
}
