import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createClient, type SupabaseClient } from '@supabase/supabase-js';

/**
 * Pushes OOS / availability changes to Supabase Realtime Broadcast on `menu:{vendor_profile_id}`.
 * Flutter clients subscribe with the anon key; the Nest server uses the service role to send.
 *
 * @see BHOJAN_MODULE2_DISC_API_CONTRACTS.md — channel `menu:{vendor_id}`, event `oos`
 */
@Injectable()
export class MenuRealtimeService {
  private readonly logger = new Logger(MenuRealtimeService.name);
  private client: SupabaseClient | null = null;

  constructor(private readonly config: ConfigService) {}

  private getClient(): SupabaseClient | null {
    const url = this.config.get<string>('SUPABASE_URL');
    const key = this.config.get<string>('SUPABASE_SERVICE_ROLE_KEY');
    if (!url || !key) {
      return null;
    }
    if (!this.client) {
      this.client = createClient(url, key, {
        auth: { autoRefreshToken: false, persistSession: false },
      });
    }
    return this.client;
  }

  /**
   * Fire-and-forget safe: never throws to callers (EP-66 must succeed if DB update succeeded).
   */
  broadcastMenuOos(vendorProfileId: string, itemId: string, isAvailable: boolean): void {
    void this.broadcastMenuOosAsync(vendorProfileId, itemId, isAvailable).catch((err: unknown) => {
      this.logger.warn(`Menu Realtime broadcast failed: ${err instanceof Error ? err.message : String(err)}`);
    });
  }

  broadcastVendorStatus(vendorProfileId: string, isOpen: boolean): void {
    void this.broadcastVendorStatusAsync(vendorProfileId, isOpen).catch((err: unknown) => {
      this.logger.warn(`Vendor Status Realtime broadcast failed: ${err instanceof Error ? err.message : String(err)}`);
    });
  }

  private async broadcastVendorStatusAsync(vendorProfileId: string, isOpen: boolean): Promise<void> {
    const supabase = this.getClient();
    if (!supabase) return;

    const channelName = `menu:${vendorProfileId}`;
    const channel = supabase.channel(channelName, { config: { broadcast: { self: true } } });

    await new Promise<void>((resolve, reject) => {
      const timer = setTimeout(() => {
        void supabase.removeChannel(channel);
        reject(new Error('Realtime subscribe timeout'));
      }, 8_000);

      channel.subscribe((status, err) => {
        if (status === 'SUBSCRIBED') {
          clearTimeout(timer);
          channel
            .send({
              type: 'broadcast',
              event: 'status',
              payload: {
                vendor_id: vendorProfileId,
                is_open: isOpen,
              },
            })
            .then(() => {
              void supabase.removeChannel(channel);
              resolve();
            })
            .catch((e: unknown) => {
              void supabase.removeChannel(channel);
              reject(e instanceof Error ? e : new Error(String(e)));
            });
        } else if (status === 'CHANNEL_ERROR' || status === 'TIMED_OUT') {
          clearTimeout(timer);
          void supabase.removeChannel(channel);
          reject(err ?? new Error(String(status)));
        }
      });
    });
  }

  private async broadcastMenuOosAsync(
    vendorProfileId: string,
    itemId: string,
    isAvailable: boolean,
  ): Promise<void> {
    const supabase = this.getClient();
    if (!supabase) {
      this.logger.debug('Menu Realtime skipped: SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY unset');
      return;
    }

    const channelName = `menu:${vendorProfileId}`;
    const channel = supabase.channel(channelName, {
      config: { broadcast: { self: true } },
    });

    await new Promise<void>((resolve, reject) => {
      const timer = setTimeout(() => {
        void supabase.removeChannel(channel);
        reject(new Error('Realtime subscribe timeout'));
      }, 8_000);

      channel.subscribe((status, err) => {
        if (status === 'SUBSCRIBED') {
          clearTimeout(timer);
          channel
            .send({
              type: 'broadcast',
              event: 'oos',
              payload: {
                vendor_id: vendorProfileId,
                item_id: itemId,
                is_available: isAvailable,
              },
            })
            .then(() => {
              void supabase.removeChannel(channel);
              resolve();
            })
            .catch((e: unknown) => {
              void supabase.removeChannel(channel);
              reject(e instanceof Error ? e : new Error(String(e)));
            });
        } else if (status === 'CHANNEL_ERROR' || status === 'TIMED_OUT') {
          clearTimeout(timer);
          void supabase.removeChannel(channel);
          reject(err ?? new Error(String(status)));
        }
      });
    });
  }
}
