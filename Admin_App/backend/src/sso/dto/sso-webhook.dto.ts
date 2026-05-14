import { IsEmail, IsIn, IsOptional, IsString } from 'class-validator';

export class SsoWebhookDto {
  @IsEmail()
  email: string;

  @IsString()
  @IsIn(['USER_DEACTIVATED', 'USER_DELETED'])
  event: string;

  @IsOptional()
  @IsString()
  reason?: string;
}
