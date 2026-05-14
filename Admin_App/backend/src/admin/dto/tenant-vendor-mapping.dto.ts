import { IsBoolean, IsInt, IsOptional, IsUUID, Min } from 'class-validator';

export class CreateTenantVendorMappingDto {
  @IsUUID()
  tenant_id: string;

  @IsUUID()
  vendor_profile_id: string;

  @IsOptional()
  @IsUUID()
  site_id?: string;

  @IsOptional()
  @IsInt()
  @Min(0)
  display_order?: number;

  @IsOptional()
  @IsBoolean()
  is_featured?: boolean;

  @IsOptional()
  @IsBoolean()
  is_visible?: boolean;
}

export class UpdateTenantVendorMappingDto {
  @IsOptional()
  @IsUUID()
  site_id?: string;

  @IsOptional()
  @IsInt()
  @Min(0)
  display_order?: number;

  @IsOptional()
  @IsBoolean()
  is_featured?: boolean;

  @IsOptional()
  @IsBoolean()
  is_visible?: boolean;
}
