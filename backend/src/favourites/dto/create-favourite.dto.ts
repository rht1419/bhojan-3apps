import { IsOptional, IsUUID } from 'class-validator';

export class CreateFavouriteDto {
    @IsOptional()
    @IsUUID()
    vendor_profile_id?: string;

    @IsOptional()
    @IsUUID()
    vendor_id?: string;
}