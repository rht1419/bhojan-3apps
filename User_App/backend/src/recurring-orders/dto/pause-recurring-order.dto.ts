import { IsDateString, IsOptional, IsString } from 'class-validator';

export class PauseRecurringOrderDto {
  @IsOptional()
  @IsDateString()
  resume_at?: string;

  @IsOptional()
  @IsString()
  reason?: string;
}
