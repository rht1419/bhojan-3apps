import { IsBoolean, IsOptional } from 'class-validator';

export class UpdateNotificationPrefDto {
  @IsOptional() @IsBoolean() push_order_updates?: boolean;
  @IsOptional() @IsBoolean() email_order_updates?: boolean;
  @IsOptional() @IsBoolean() sms_order_updates?: boolean;
  @IsOptional() @IsBoolean() push_promotions?: boolean;
  @IsOptional() @IsBoolean() push_broadcasts?: boolean;
  @IsOptional() @IsBoolean() email_digest?: boolean;
}
