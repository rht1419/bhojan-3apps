import { Type } from 'class-transformer';
import {
  IsArray,
  IsBoolean,
  IsInt,
  IsOptional,
  IsString,
  Max,
  Min,
  Matches,
  ValidateNested,
} from 'class-validator';

export class ScheduleDayDto {
  // 0=Sunday … 6=Saturday
  @IsInt()
  @Min(0)
  @Max(6)
  day_of_week: number;

  @IsBoolean()
  is_closed: boolean;

  // HH:MM in IST, e.g. "09:00"
  @IsOptional()
  @IsString()
  @Matches(/^\d{2}:\d{2}$/)
  open_time_ist?: string;

  @IsOptional()
  @IsString()
  @Matches(/^\d{2}:\d{2}$/)
  close_time_ist?: string;
}

export class UpsertHoursDto {
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => ScheduleDayDto)
  schedules: ScheduleDayDto[];
}
