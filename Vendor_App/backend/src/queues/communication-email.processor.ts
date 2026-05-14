import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';

import { PrismaService } from '../prisma/prisma.service.js';

export interface CommunicationEmailJob {
  to: string;
  template: string;
  variables: Record<string, string>;
}

@Processor('communication-email')
export class CommunicationEmailProcessor {
  private readonly logger = new Logger(CommunicationEmailProcessor.name);

  constructor(private readonly prisma: PrismaService) {}


  @Process('send-email')
  async handle(job: Job<CommunicationEmailJob>): Promise<void> {
    const { to, template, variables } = job.data;

    try {
      this.logger.log(`Sending email template "${template}" to ${to}`);
      
      // 1. Mock rendering/sending
      // In a real scenario, we'd use a service like SendGrid or Resend here.
      const subject = `Bhojan Update: ${template}`;
      const message = `Email sent to ${to} using template ${template} with variables ${JSON.stringify(variables)}`;

      // 2. Log to CommunicationLog
      await this.prisma.communicationLog.create({
        data: {
          recipient: to,
          channel: 'EMAIL',
          subject,
          message,
          type: template,
          status: 'SENT',
          sent_at: new Date(),
        },
      });

      this.logger.log(`Email log created for ${to}`);
    } catch (error) {
      this.logger.error(`Failed to send email to ${to}: ${error.message}`);
      
      await this.prisma.communicationLog.create({
        data: {
          recipient: to,
          channel: 'EMAIL',
          message: `Failed to send template ${template}`,
          type: template,
          status: 'FAILED',
          error: error.message,
        },
      });
    }
  }
}

