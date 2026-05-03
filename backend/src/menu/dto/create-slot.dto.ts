import { IsInt, IsString, IsOptional, IsArray, Min, Max, Matches } from 'class-validator';

export class CreateSlotDto {
  @IsInt()
  @Min(-1)
  @Max(6)
  day_of_week: number; // 0=Mon…6=Sun; -1 = every day

  @IsString()
  @Matches(/^\d{2}:\d{2}$/)
  start_time_ist: string; // "HH:MM" in IST

  @IsString()
  @Matches(/^\d{2}:\d{2}$/)
  end_time_ist: string;

  @IsOptional()
  @IsString()
  label?: string;

  @IsArray()
  @IsString({ each: true })
  category_ids: string[];
}
