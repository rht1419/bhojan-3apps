import { Process, Processor } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';
import { PrismaService } from '../prisma/prisma.service.js';

@Processor('communication-sms')
export class CommunicationSmsProcessor {
  private readonly logger = new Logger(CommunicationSmsProcessor.name);

  constructor(private prisma: PrismaService) {}

  @Process('send-sms')
  async handleSms(job: Job<{ to: string; message: string; type?: string }>) {
    const { to, message, type } = job.data;

    try {
      this.logger.log(`Processing SMS job ${job.id} to ${to}...`);
      
      // 1. Mock sending logic (e.g. MSG91, Twilio)
      this.logger.debug(`SMS sent to ${to}: ${message}`);

      // 2. Create CommunicationLog
      await this.prisma.communicationLog.create({
        data: {
          recipient: to,
          channel: 'SMS',
          message,
          type: type || 'GENERAL',
          status: 'SENT',
          sent_at: new Date(),
        },
      });

      return { success: true };
    } catch (error) {
      this.logger.error(`Failed to send SMS to ${to}: ${error.message}`);
      
      await this.prisma.communicationLog.create({
        data: {
          recipient: to,
          channel: 'SMS',
          message,
          type: type || 'GENERAL',
          status: 'FAILED',
          error: error.message,
        },
      });
      
      throw error;
    }
  }
}

