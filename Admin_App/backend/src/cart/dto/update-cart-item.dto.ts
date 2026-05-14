import { IsInt, IsOptional, IsUUID, IsArray, IsString, Min } from 'class-validator';

export class UpdateCartItemDto {
  @IsOptional()
  @IsInt()
  @Min(0)
  quantity?: number;

  @IsOptional()
  @IsUUID()
  variant_id?: string;

  @IsOptional()
  @IsArray()
  @IsUUID('4', { each: true })
  addon_ids?: string[];

  @IsOptional()
  @IsString()
  notes?: string;
}
