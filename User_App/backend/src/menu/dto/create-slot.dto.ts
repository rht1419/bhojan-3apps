import { IsInt, IsString, IsOptional, IsArray, Min, Max, Matches, ArrayMinSize } from 'class-validator';

export class CreateSlotDto {
  @IsArray()
  @ArrayMinSize(1)
  @IsInt({ each: true })
  @Min(-1, { each: true })
  @Max(6, { each: true })
  days_of_week: number[]; // e.g. [0,1,2]; [-1] = every day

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
