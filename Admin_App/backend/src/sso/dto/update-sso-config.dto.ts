import { OmitType, PartialType } from '@nestjs/mapped-types';
import { CreateSsoConfigDto } from './create-sso-config.dto.js';

export class UpdateSsoConfigDto extends PartialType(OmitType(CreateSsoConfigDto, ['tenant_id'])) {}
