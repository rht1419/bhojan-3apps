import { IsEnum, IsString } from 'class-validator';
import { AppType, NotifPlatform } from '@prisma/client';

export class RegisterDeviceDto {
  @IsString() fcm_token: string;
  @IsEnum(NotifPlatform) platform: NotifPlatform;
  @IsEnum(AppType) app_type: AppType;
}
