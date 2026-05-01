import { IsUUID, IsInt, Min, Max, IsOptional, IsString, MaxLength } from 'class-validator';

export class CreateRatingDto {
    @IsOptional()
    @IsUUID()
    vendor_profile_id?: string;

    @IsOptional()
    @IsUUID()
    vendor_id?: string;

    @IsInt()
    @Min(1)
    @Max(5)
    rating: number;

    @IsOptional()
    @IsString()
    @MaxLength(500)
    review?: string;
}
