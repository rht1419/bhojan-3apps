import { RecurringFrequency } from '@prisma/client';

export class UpdateRecurringOrderDto {
  items?: Array<{
    menu_item_id: string;
    variant_id?: string;
    addon_ids?: string[];
    quantity: number;
  }>;
  frequency?: RecurringFrequency;
  delivery_time_slot?: string;
  delivery_address?: {
    line1: string;
    city: string;
    pincode: string;
    lat?: number;
    lng?: number;
  };
  notes?: string;
}
