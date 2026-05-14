import { Injectable, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createClient, SupabaseClient } from '@supabase/supabase-js';

@Injectable()
export class RealtimeService implements OnModuleInit {
  private supabase: SupabaseClient;

  constructor(private readonly configService: ConfigService) {}

  onModuleInit() {
    const supabaseUrl = this.configService.get<string>('SUPABASE_URL');
    const supabaseKey = this.configService.get<string>('SUPABASE_SERVICE_ROLE_KEY');

    if (supabaseUrl && supabaseKey) {
      this.supabase = createClient(supabaseUrl, supabaseKey);
    }
  }

  /**
   * Broadcast a message to a Supabase Realtime channel.
   * @param channelName e.g. 'admin:orders'
   * @param event e.g. 'ORDER_UPDATED'
   * @param payload any JSON-serializable object
   */
  async broadcast(channelName: string, event: string, payload: any) {
    if (!this.supabase) return;

    try {
      const channel = this.supabase.channel(channelName);
      await channel.subscribe(async (status) => {
        if (status === 'SUBSCRIBED') {
          await channel.send({
            type: 'broadcast',
            event,
            payload,
          });
          // Unsubscribe after sending if it's a one-off broadcast
          // Or we could keep a pool of channels. For now, simple is better.
          this.supabase.removeChannel(channel);
        }
      });
    } catch (error) {
      console.error(`[RealtimeService] Failed to broadcast to ${channelName}:`, error);
    }
  }
}
