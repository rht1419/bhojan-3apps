import { IsOptional, IsUUID, IsDateString } from 'class-validator';

export class DiscoveryAnalyticsQueryDto {
    @IsOptional()
    @IsUUID()
    tenant_id?: string;

    @IsDateString()
    from: string;

    @IsDateString()
    to: string;
}
