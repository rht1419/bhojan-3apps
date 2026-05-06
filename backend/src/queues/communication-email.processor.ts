import { Processor, Process } from '@nestjs/bull';
import { Logger } from '@nestjs/common';
import type { Job } from 'bull';

export interface CommunicationEmailJob {
  to: string;
  template: string;
  variables: Record<string, string>;
}

@Processor('communication-email')
export class CommunicationEmailProcessor {
  private readonly logger = new Logger(CommunicationEmailProcessor.name);

  @Process()
  async handle(job: Job<CommunicationEmailJob>): Promise<void> {
    // TODO: Phase 8 (Shreyas)
    // 1. Render email template with variables (order confirmation, refund, etc.)
    // 2. Send via SMTP / SendGrid / Resend
    this.logger.log(`Sending email template "${job.data.template}" to ${job.data.to}`);
  }
}
