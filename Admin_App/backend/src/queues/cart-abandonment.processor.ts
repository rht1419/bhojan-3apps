import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';
import { FcmService } from '../notifications/fcm.service.js';
import { NotificationsService } from '../notifications/notifications.service.js';


export interface CartAbandonmentJob {
  user_id: string;
  cart_session_id: string;
}

@Processor('cart-abandonment')
export class CartAbandonmentProcessor {
  private readonly logger = new Logger(CartAbandonmentProcessor.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly fcm: FcmService,
    private readonly notificationsService: NotificationsService,
  ) {}


  @Process('check-abandonment')
  async handle(job: Job<CartAbandonmentJob>): Promise<void> {
    const { user_id, cart_session_id } = job.data;

    try {
      // 1. Verify cart is still ACTIVE and has items
      const session = await this.prisma.cartSession.findUnique({
        where: { id: cart_session_id },
        include: {
          items: true,
        },
      });

      if (!session || session.status !== 'ACTIVE' || session.items.length === 0) {
        this.logger.debug(`Cart session ${cart_session_id} no longer active or empty. Skipping nudge.`);
        return;
      }

      // 2. Fetch user's device tokens
      const user = await this.prisma.user.findUnique({
        where: { id: user_id },
        include: {
          device_tokens: {
            where: { app_type: 'USER' },
          },
        },
      });

      if (!user || user.device_tokens.length === 0) {
        this.logger.debug(`No user device tokens found for user ${user_id}.`);
        return;
      }

      const prefs = await this.notificationsService.getPushPreferenceFlags(user_id);
      if (!prefs.push_promotions) {
        this.logger.debug(`User ${user_id} opted out of promotional pushes; skipping cart nudge.`);
        return;
      }

      // 3. Send FCM nudge
      const tokens = user.device_tokens.map((t) => t.fcm_token);
      const title = 'Items left in your cart!';
      const body = 'You have items waiting in your cart. Complete your order now!';

      await this.fcm.sendToTokens(tokens, {
        title,
        body,
        data: { cart_id: cart_session_id, type: 'CART_ABANDONMENT' },
      });

      // 4. Log to NotificationLog
      await this.prisma.notificationLog.create({
        data: {
          user_id,
          title,
          body,
          type: 'CART_ABANDONMENT',
          data: { cart_id: cart_session_id },
        },
      });

      this.logger.log(`Sent cart abandonment nudge to user ${user_id}`);
    } catch (error) {
      this.logger.error(`Failed to process cart abandonment for ${cart_session_id}: ${error.message}`);
    }
  }
}

