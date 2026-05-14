import { IsUUID, IsInt, IsOptional, IsArray, IsString, Min } from 'class-validator';

export class AddCartItemDto {
  @IsUUID()
  vendor_id: string;

  @IsUUID()
  tenant_id: string;

  @IsUUID()
  menu_item_id: string;

  @IsOptional()
  @IsUUID()
  variant_id?: string;

  @IsOptional()
  @IsArray()
  @IsUUID('4', { each: true })
  addon_ids?: string[];

  @IsInt()
  @Min(1)
  quantity: number;

  @IsOptional()
  @IsString()
  notes?: string;
}
