import { IsString, Matches } from 'class-validator';

export class PasswordResetVerifyDto {
  @Matches(/^\+91[6-9]\d{9}$/, { message: 'Phone must be a valid Indian mobile number (+91XXXXXXXXXX)' })
  phone: string;

  @IsString()
  @Matches(/^\d{6}$/, { message: 'OTP must be exactly 6 digits' })
  otp: string;

  @IsString()
  @Matches(/^(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*()_+\-=\[\]{};':"\\|,.<>/?]).{8,}$/, {
    message: 'Password must be at least 8 characters with 1 uppercase, 1 number, and 1 special character',
  })
  new_password: string;
}
