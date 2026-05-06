import { RecurringFrequency } from '@prisma/client';

export class CreateRecurringOrderDto {
  vendor_profile_id: string;
  tenant_id: string;
  items: Array<{
    menu_item_id: string;
    variant_id?: string;
    addon_ids?: string[];
    quantity: number;
  }>;
  frequency: RecurringFrequency;
  start_date: string;
  delivery_time_slot?: string;
  delivery_type: string;
  delivery_address?: {
    line1: string;
    city: string;
    pincode: string;
    lat?: number;
    lng?: number;
  };
  notes?: string;
}
