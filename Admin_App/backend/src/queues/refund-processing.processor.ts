import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service.js';
import { FcmService } from '../notifications/fcm.service.js';
import { NotificationsService } from '../notifications/notifications.service.js';

type RefundWithRelations = Prisma.RefundGetPayload<{
  include: {
    order: {
      include: {
        user: {
          include: { device_tokens: true };
        };
      };
    };
  };
}>;


export interface RefundProcessingJob {
  refund_id: string;
}

@Processor('refund-processing')
export class RefundProcessingProcessor {
  private readonly logger = new Logger(RefundProcessingProcessor.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly fcmService: FcmService,
    private readonly notificationsService: NotificationsService,
  ) {}

  @Process('process-refund')
  async handle(job: Job<RefundProcessingJob>): Promise<void> {
    const { refund_id } = job.data;

    this.logger.log(`Processing refund ID: ${refund_id}`);

    // 1. Fetch Refund with Order and User details
    const refund = await this.prisma.refund.findUnique({
      where: { id: refund_id },
      include: {
        order: {
          include: {
            user: {
              include: {
                device_tokens: {
                  where: { app_type: 'USER' },
                },
              },
            },
          },
        },
      },
    }) as RefundWithRelations | null;

    if (!refund) {
      this.logger.error(`Refund ${refund_id} not found`);
      return;
    }

    if (refund.status === 'PROCESSED') {
      this.logger.warn(`Refund ${refund_id} already processed`);
      return;
    }

    // 2. Perform Refund (Atomic Transaction)
    try {
      await this.prisma.$transaction(async (tx) => {
        // Update Refund Status
        await tx.refund.update({
          where: { id: refund_id },
          data: {
            status: 'PROCESSED',
            processed_at: new Date(),
          },
        });

        // Credit Wallet if applicable
        const isWalletPayment = refund.order.payment_method === 'WALLET' || 
                               refund.order.payment_method === 'SPLIT' || 
                               Number(refund.order.wallet_amount_used) > 0;

        if (isWalletPayment) {
          const userWallet = await tx.userWallet.findUnique({
            where: { user_id: refund.order.user_id },
          });

          if (userWallet) {
            // We refund the specific amount requested, or the wallet portion?
            // Usually, we refund the 'amount' field in Refund model
            await tx.userWallet.update({
              where: { id: userWallet.id },
              data: { balance: { increment: refund.amount } },
            });

            await tx.walletTransaction.create({
              data: {
                wallet_id: userWallet.id,
                order_id: refund.order_id,
                amount: refund.amount,
                type: 'REFUND',
                note: `Refund for order #${refund.order.order_number}: ${refund.reason}`,
              },
            });
          }
        }
      });

      const title = 'Refund Processed';
      const body = `A refund of ₹${Number(refund.amount).toFixed(2)} for your order #${refund.order.order_number} has been processed successfully.`;

      await this.prisma.notificationLog.create({
        data: {
          user_id: refund.order.user_id,
          order_id: refund.order_id,
          title,
          body,
          type: 'REFUND',
          data: { deep_link: `/orders/${refund.order_id}/track` },
        },
      });

      const prefs = await this.notificationsService.getPushPreferenceFlags(refund.order.user_id);
      const userTokens = refund.order.user.device_tokens.map((t) => t.fcm_token);
      if (userTokens.length > 0 && prefs.push_order_updates) {
        await this.fcmService.sendToTokens(userTokens, {
          title,
          body,
          data: {
            order_id: refund.order_id,
            refund_id,
            type: 'REFUND_PROCESSED',
            deep_link: `/orders/${refund.order_id}/track`,
          },
        });
      }

      this.logger.log(`Successfully processed refund ${refund_id}`);
    } catch (error) {
      this.logger.error(`Failed to process refund ${refund_id}: ${error.message}`);
      throw error; // Re-throw to allow BullMQ to retry if needed
    }
  }
}
