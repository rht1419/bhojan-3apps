import { RecurringFrequency } from '@prisma/client';
import { IsArray, IsDateString, IsEnum, IsInt, IsNumber, IsOptional, IsString, IsUUID, Min, ValidateNested } from 'class-validator';
import { Type } from 'class-transformer';

class RecurringOrderItemDto {
  @IsUUID()
  menu_item_id: string;

  @IsOptional()
  @IsUUID()
  variant_id?: string;

  @IsOptional()
  @IsArray()
  @IsUUID(undefined, { each: true })
  addon_ids?: string[];

  @IsInt()
  @Min(1)
  quantity: number;
}

class DeliveryAddressDto {
  @IsOptional()
  @IsString()
  line1?: string;

  @IsOptional()
  @IsString()
  city?: string;

  @IsOptional()
  @IsString()
  pincode?: string;

  @IsOptional()
  @IsNumber()
  lat?: number;

  @IsOptional()
  @IsNumber()
  lng?: number;
}

export class UpdateRecurringOrderDto {
  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => RecurringOrderItemDto)
  items?: Array<{
    menu_item_id: string;
    variant_id?: string;
    addon_ids?: string[];
    quantity: number;
  }>;

  @IsOptional()
  @IsArray()
  @IsInt({ each: true })
  days?: number[];

  @IsOptional()
  @IsEnum(RecurringFrequency)
  frequency?: RecurringFrequency;

  @IsOptional()
  @IsUUID()
  delivery_time_slot?: string;

  @IsOptional()
  @ValidateNested()
  @Type(() => DeliveryAddressDto)
  delivery_address?: {
    line1: string;
    city: string;
    pincode: string;
    lat?: number;
    lng?: number;
  };

  @IsOptional()
  @IsString()
  notes?: string;

  @IsOptional()
  @IsDateString()
  start_date?: string;
}
