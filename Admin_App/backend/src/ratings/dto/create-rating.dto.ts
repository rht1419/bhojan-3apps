import { IsUUID, IsInt, Min, Max, IsOptional, IsString, MaxLength } from 'class-validator';

export class CreateRatingDto {
    // Contract v1.6 does not require vendor_id in body for EP-68/69.
    // Keep optional for backward compatibility until order-service linkage is fully available.
    @IsOptional()
    @IsUUID()
    vendor_profile_id?: string;

    @IsInt()
    @Min(1)
    @Max(5)
    rating: number;

    @IsOptional()
    @IsString()
    @MaxLength(500)
    review?: string;
}
