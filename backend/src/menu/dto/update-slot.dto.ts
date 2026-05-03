import { IsInt, IsString, IsOptional, IsArray, Min, Max, Matches } from 'class-validator';

export class UpdateSlotDto {
  @IsOptional()
  @IsInt()
  @Min(-1)
  @Max(6)
  day_of_week?: number;

  @IsOptional()
  @IsString()
  @Matches(/^\d{2}:\d{2}$/)
  start_time_ist?: string;

  @IsOptional()
  @IsString()
  @Matches(/^\d{2}:\d{2}$/)
  end_time_ist?: string;

  @IsOptional()
  @IsString()
  label?: string;

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  category_ids?: string[];
}
