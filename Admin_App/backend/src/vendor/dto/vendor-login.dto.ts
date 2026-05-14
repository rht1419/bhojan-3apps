import { IsNotEmpty, IsString } from 'class-validator';

export class VendorLoginDto {
  @IsString()
  @IsNotEmpty()
  phone: string;

  @IsString()
  @IsNotEmpty()
  password: string;
}
