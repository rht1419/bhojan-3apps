import { IsNumber, IsOptional, IsString, Min, MinLength } from 'class-validator';

export class AdminIssueRefundDto {
  @IsNumber()
  @Min(0.01)
  amount!: number;

  @IsOptional()
  @IsString()
  @MinLength(3)
  reason?: string;
}

