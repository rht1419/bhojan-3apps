import {
  IsString,
  IsNotEmpty,
  IsOptional,
  IsBoolean,
  IsNumber,
  IsPositive,
  IsEnum,
  IsUUID,
  IsInt,
  Min,
} from 'class-validator';
import { Type } from 'class-transformer';
import { ValidateNested, IsArray, IsOptional as IsOpt, IsObject } from 'class-validator';
import { FoodType } from '@prisma/client';

export class VariantDto {
  @IsOpt()
  @IsString()
  id?: string;

  @IsString()
  @IsNotEmpty()
  name: string;

  @IsNumber()
  @Min(0)
  price_delta: number;
}

export class ItemAttributesDto {
  @IsOptional()
  @IsInt()
  @Min(0)
  calories_kcal?: number;

  @IsOptional()
  @IsInt()
  @Min(0)
  protein_g?: number;

  @IsOptional()
  @IsBoolean()
  is_healthy?: boolean;

  @IsOptional()
  @IsInt()
  @Min(0)
  spice_level?: number;
}

export class CreateMenuItemDto {
  @IsString()
  @IsNotEmpty()
  name: string;

  @IsOptional()
  @IsString()
  description?: string;

  @IsNumber()
  @IsPositive()
  base_price: number;

  @IsEnum(FoodType)
  food_type: FoodType;

  @IsUUID()
  category_id: string;

  @IsOptional()
  @IsBoolean()
  is_available?: boolean;

  @IsOptional()
  @IsBoolean()
  is_featured?: boolean;

  @IsOptional()
  @IsString()
  image_url?: string;

  @IsOptional()
  @IsInt()
  @Min(0)
  prep_time_mins?: number;

  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => VariantDto)
  variants?: VariantDto[];

  @IsOptional()
  @IsObject()
  @ValidateNested()
  @Type(() => ItemAttributesDto)
  attributes?: ItemAttributesDto;
}
