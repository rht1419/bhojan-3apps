import { IsUUID, IsEnum, IsOptional, IsString, IsNumber, IsDateString, IsObject, Min } from 'class-validator';
import { DeliveryType, PaymentMethod } from '@prisma/client';

export class PlaceOrderDto {
  @IsUUID()
  cart_session_id: string;

  @IsOptional()
  @IsEnum(['INSTANT', 'PRE_ORDER', 'BULK'])
  order_type?: string;

  @IsOptional()
  @IsDateString()
  scheduled_for?: string;

  @IsEnum(PaymentMethod)
  payment_method: PaymentMethod;

  @IsOptional()
  @IsNumber()
  @Min(0)
  wallet_amount?: number;

  @IsOptional()
  @IsString()
  coupon_code?: string;

  @IsEnum(DeliveryType)
  delivery_type: DeliveryType;

  @IsOptional()
  @IsString()
  delivery_address?: string;

  @IsOptional()
  @IsObject()
  notes?: { instructions?: string; dietary_tags?: string[]; allergen_note?: string };
}
