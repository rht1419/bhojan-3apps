import { IsEmail } from 'class-validator';

export class InitiateSsoDto {
  @IsEmail()
  email: string;
}
