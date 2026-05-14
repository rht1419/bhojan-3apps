import { IsDateString, IsOptional, IsString } from 'class-validator';

export class CreateHolidayDto {
  @IsDateString() date: string;
  @IsOptional() @IsString() reason?: string;
}
