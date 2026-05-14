import { IsString, IsNumber, Min, Max, IsOptional } from 'class-validator';

export class RateOrderDto {
  @IsNumber()
  @Min(1)
  @Max(5)
  rating: number;

  @IsString()
  @IsOptional()
  review?: string;
}
