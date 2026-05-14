import { IsUUID } from 'class-validator';

export class CreateFavouriteDto {
    @IsUUID()
    vendor_profile_id: string;
}