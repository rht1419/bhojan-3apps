import { IsInt, IsNotEmpty, Min } from 'class-validator';

export class UpdateEtaDto {
  @IsNotEmpty()
  @IsInt()
  @Min(1)
  eta_mins: number;
}
