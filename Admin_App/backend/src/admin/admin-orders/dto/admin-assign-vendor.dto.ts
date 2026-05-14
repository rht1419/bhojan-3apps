import { IsUUID } from 'class-validator';

export class AdminAssignVendorDto {
  @IsUUID()
  vendor_id!: string;
}

