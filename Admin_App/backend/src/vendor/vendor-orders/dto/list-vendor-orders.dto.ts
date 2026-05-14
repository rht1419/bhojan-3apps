import { IsDateString, IsEnum, IsIn, IsInt, IsOptional, Min } from 'class-validator';
import { Type } from 'class-transformer';
import { OrderStatus, OrderType } from '@prisma/client';

export class ListVendorOrdersDto {
  @IsOptional()
  @IsEnum(OrderStatus, { each: true })
  // To allow parsing comma-separated strings if needed, we might use a Transform, but standard array validation suffices if passed properly.
  // For standard query params, array items might come as ?status=PLACED&status=ACCEPTED or comma separated.
  status?: OrderStatus[];

  @IsOptional()
  @IsEnum(OrderType)
  type?: OrderType;

  @IsOptional()
  @IsDateString()
  from?: string;

  @IsOptional()
  @IsDateString()
  to?: string;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  page?: number = 1;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  limit?: number = 30;

  /**
   * Sort order for placed_at field.
   * Use `asc` for Kitchen Display (oldest-first — FIFO queue).
   * Defaults to `desc` (newest first) for the vendor dashboard.
   */
  @IsOptional()
  @IsIn(['asc', 'desc'])
  sort?: 'asc' | 'desc' = 'desc';
}
