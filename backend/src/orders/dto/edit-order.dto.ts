import { IsOptional, IsArray, IsString } from 'class-validator';

export class EditOrderDto {
  @IsOptional()
  @IsArray()
  add_items?: any[];

  @IsOptional()
  @IsArray()
  update_items?: { order_item_id: string; quantity: number }[];

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  remove_item_ids?: string[];

  @IsOptional()
  @IsString()
  notes?: string;
}
