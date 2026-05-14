import { IsOptional, IsUUID } from 'class-validator';

export class DefaultLocationDto {
  @IsUUID()
  tenant_id: string;

  @IsUUID()
  site_id: string;

  @IsOptional()
  @IsUUID()
  vendor_profile_id?: string;
}
