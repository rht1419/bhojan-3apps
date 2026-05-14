import { IsArray, IsInt, IsNotEmpty, IsOptional, IsString, IsUUID, Min, ValidateNested } from 'class-validator';
import { Type } from 'class-transformer';

export class UpdateItemDto {
  @IsUUID()
  @IsNotEmpty()
  order_item_id: string;

  @IsInt()
  @Min(1)
  quantity: number;
}

export class EditVendorOrderDto {
  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => UpdateItemDto)
  update_items?: UpdateItemDto[];

  @IsOptional()
  @IsArray()
  @IsUUID('4', { each: true })
  remove_item_ids?: string[];

  @IsNotEmpty()
  @IsString()
  reason: string;
}
