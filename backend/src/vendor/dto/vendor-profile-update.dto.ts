import { IsOptional, IsString, IsArray, ValidateNested, Matches } from 'class-validator';
import { Type } from 'class-transformer';

class OperatingHoursDto {
  @IsOptional()
  @IsString()
  @Matches(/^([01]\d|2[0-3]):[0-5]\d$/, { message: 'open_time must be in HH:mm format' })
  open_time?: string;

  @IsOptional()
  @IsString()
  @Matches(/^([01]\d|2[0-3]):[0-5]\d$/, { message: 'close_time must be in HH:mm format' })
  close_time?: string;

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  days_of_week?: string[];
}

export class VendorProfileUpdateDto {
  @IsOptional()
  @ValidateNested()
  @Type(() => OperatingHoursDto)
  operating_hours?: OperatingHoursDto;
}
