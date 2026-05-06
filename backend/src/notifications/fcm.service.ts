import { Injectable, Logger } from '@nestjs/common';

export interface FcmPayload {
  title: string;
  body: string;
  data?: Record<string, string>;
}

@Injectable()
export class FcmService {
  private readonly logger = new Logger(FcmService.name);

  async sendToToken(fcmToken: string, payload: FcmPayload): Promise<void> {
    // TODO: call Firebase Admin SDK messaging().send()
    this.logger.log(`FCM send to token: ${fcmToken.slice(0, 20)}…`);
  }

  async sendToTokens(fcmTokens: string[], payload: FcmPayload): Promise<void> {
    // TODO: call Firebase Admin SDK messaging().sendEachForMulticast()
    this.logger.log(`FCM multicast to ${fcmTokens.length} tokens`);
  }

  async sendToTopic(topic: string, payload: FcmPayload): Promise<void> {
    // TODO: call Firebase Admin SDK messaging().sendToTopic()
    this.logger.log(`FCM send to topic: ${topic}`);
  }
}
