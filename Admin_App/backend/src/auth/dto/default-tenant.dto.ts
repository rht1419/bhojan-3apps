import { IsUUID } from 'class-validator';

export class DefaultTenantDto {
  @IsUUID()
  tenant_id: string;
}
