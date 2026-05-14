import { IsEnum, IsObject, IsOptional, IsString, IsUrl, IsUUID } from 'class-validator';
import { SSOProvider } from '@prisma/client';

export class CreateSsoConfigDto {
  @IsUUID()
  tenant_id: string;

  @IsEnum(SSOProvider)
  provider: SSOProvider;

  @IsString()
  client_id: string;

  @IsString()
  client_secret: string;

  @IsUrl()
  discovery_url: string;

  @IsOptional()
  @IsObject()
  attribute_map?: Record<string, string>;
}
