import { Matches } from 'class-validator';

export class PasswordResetRequestDto {
  @Matches(/^\+91[6-9]\d{9}$/, { message: 'Phone must be a valid Indian mobile number (+91XXXXXXXXXX)' })
  phone: string;
}
