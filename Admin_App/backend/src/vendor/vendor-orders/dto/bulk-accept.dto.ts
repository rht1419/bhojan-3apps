import { ArrayMinSize, IsArray, IsInt, IsNotEmpty, IsUUID, Min } from 'class-validator';

export class BulkAcceptDto {
  @IsArray()
  @ArrayMinSize(1)
  @IsUUID('4', { each: true })
  order_ids: string[];

  @IsNotEmpty()
  @IsInt()
  @Min(1)
  eta_mins: number;
}
