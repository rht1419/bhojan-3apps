import { IsEnum, IsOptional, IsString } from 'class-validator';
import { AppType, NotifPlatform } from '@prisma/client';

export class RegisterDeviceDto {
  @IsString() fcm_token: string;
  @IsEnum(NotifPlatform) platform: NotifPlatform;
  @IsOptional() @IsString() device_id?: string;
  @IsOptional() @IsString() app_version?: string;
  @IsOptional() @IsEnum(AppType) app_type?: AppType;
}
