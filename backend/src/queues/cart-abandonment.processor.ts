import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';

export interface CartAbandonmentJob {
  user_id: string;
  cart_session_id: string;
}

@Processor('cart-abandonment')
export class CartAbandonmentProcessor {
  private readonly logger = new Logger(CartAbandonmentProcessor.name);

  constructor(private readonly prisma: PrismaService) {}

  @Process()
  async handle(job: Job<CartAbandonmentJob>): Promise<void> {
    // TODO: Phase 2 (Shreyas)
    // 1. Verify cart still has items (user may have already checked out)
    // 2. If yes: send FCM "You left items in your cart" nudge
    // 3. Log NotificationLog entry
    // Triggered 30 min after last cart activity with no checkout
    this.logger.log(`Cart abandonment nudge for user ${job.data.user_id}`);
  }
}
