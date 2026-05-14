import { IsString, IsOptional, IsArray, ValidateNested, IsIn, IsUUID, IsObject } from 'class-validator';
import { Type } from 'class-transformer';
import { BroadcastSegmentType } from '@prisma/client';

export class BroadcastSegmentDto {
  @IsString()
  @IsIn(['ALL', 'ALL_VENDORS', 'SPECIFIC_TENANT', 'SPECIFIC_VENDOR'])
  type: BroadcastSegmentType;

  @IsOptional()
  @IsUUID()
  tenant_id?: string;

  @IsOptional()
  @IsUUID()
  vendor_id?: string;

  @IsOptional()
  @IsString()
  @IsIn(['USER', 'VENDOR'])
  role?: string;
}

export class CreateBroadcastDto {
  @IsString()
  title: string;

  @IsString()
  body: string;

  @IsArray()
  @IsString({ each: true })
  @IsIn(['PUSH', 'EMAIL'], { each: true })
  channels: string[];

  @ValidateNested()
  @Type(() => BroadcastSegmentDto)
  segment: BroadcastSegmentDto;

  @IsOptional()
  @IsString()
  deep_link?: string;

  @IsOptional()
  @IsObject()
  data?: Record<string, any>;

  @IsOptional()
  @IsString()
  schedule_at?: string;
}
