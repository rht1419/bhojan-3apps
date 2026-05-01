import { IsUUID } from 'class-validator';

export class CreateFavouriteDto {
    @IsUUID()
    vendor_id: string;
}