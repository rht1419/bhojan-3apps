import { RecurringFrequency } from '@prisma/client';
import { DeliveryType } from '@prisma/client';
import {
  IsArray,
  IsDateString,
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsString,
  IsUUID,
  Min,
  ValidateNested,
} from 'class-validator';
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
  @IsString()
  @IsNotEmpty()
  line1: string;

  @IsString()
  @IsNotEmpty()
  city: string;

  @IsString()
  @IsNotEmpty()
  pincode: string;

  @IsOptional()
  @IsNumber()
  lat?: number;

  @IsOptional()
  @IsNumber()
  lng?: number;
}

export class CreateRecurringOrderDto {
  @IsUUID()
  vendor_profile_id: string;

  @IsUUID()
  tenant_id: string;

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => RecurringOrderItemDto)
  items: Array<{
    menu_item_id: string;
    variant_id?: string;
    addon_ids?: string[];
    quantity: number;
  }>;

  @IsArray()
  @IsInt({ each: true })
  days: number[];

  @IsEnum(RecurringFrequency)
  frequency: RecurringFrequency;

  @IsDateString()
  start_date: string;

  /** ISO-8601 instant (UTC recommended) for first auto-place; preserves user's pickup time. */
  @IsOptional()
  @IsDateString()
  first_run_at?: string;

  @IsOptional()
  @IsUUID()
  delivery_time_slot?: string;

  @IsEnum(DeliveryType)
  delivery_type: DeliveryType;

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
}
