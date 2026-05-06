/* eslint-disable @typescript-eslint/no-unsafe-assignment */
/* eslint-disable @typescript-eslint/no-unsafe-call */
/* eslint-disable @typescript-eslint/no-unsafe-member-access */
import { Injectable, Logger } from '@nestjs/common';
import {
  cert,
  getApp,
  getApps,
  initializeApp,
  type App,
} from 'firebase-admin/app';
import { getMessaging } from 'firebase-admin/messaging';

export interface FcmPayload {
  title: string;
  body: string;
  data?: Record<string, string>;
}

@Injectable()
export class FcmService {
  private readonly logger = new Logger(FcmService.name);
  private messaging: any = null;

  private getMessaging(): any {
    if (this.messaging) return this.messaging;

    const projectId = process.env.FIREBASE_PROJECT_ID;
    const clientEmail = process.env.FIREBASE_CLIENT_EMAIL;
    const privateKey = process.env.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, '\n');

    if (!projectId || !clientEmail || !privateKey) {
      this.logger.warn(
        'FCM env vars missing. Skipping push send (set FIREBASE_PROJECT_ID, FIREBASE_CLIENT_EMAIL, FIREBASE_PRIVATE_KEY).',
      );
      return null;
    }

    try {
      const app: App = getApps().some(
        (existingApp) => existingApp.name === 'bhojan-fcm',
      )
        ? getApp('bhojan-fcm')
        : initializeApp(
            {
              credential: cert({
                projectId,
                clientEmail,
                privateKey,
              }),
            },
            'bhojan-fcm',
          );
      this.messaging = getMessaging(app);
      return this.messaging;
    } catch (error) {
      this.logger.error(
        'Failed to initialize Firebase Admin SDK',
        error as Error,
      );
      return null;
    }
  }

  private toMessagePayload(payload: FcmPayload) {
    return {
      notification: {
        title: payload.title,
        body: payload.body,
      },
      data: payload.data ?? {},
      android: { priority: 'high' as const },
      apns: {
        payload: {
          aps: { sound: 'default' },
        },
      },
    };
  }

  async sendToToken(fcmToken: string, payload: FcmPayload): Promise<void> {
    const messaging = this.getMessaging();
    if (!messaging) return;

    try {
      await messaging.send({
        token: fcmToken,
        ...this.toMessagePayload(payload),
      });
      this.logger.debug(`FCM sent to token ${fcmToken.slice(0, 12)}...`);
    } catch (error) {
      this.logger.error(
        `FCM sendToToken failed for ${fcmToken.slice(0, 12)}...`,
        error as Error,
      );
      throw error;
    }
  }

  async sendToTokens(fcmTokens: string[], payload: FcmPayload): Promise<void> {
    if (!fcmTokens.length) return;
    const messaging = this.getMessaging();
    if (!messaging) return;

    try {
      const response = await messaging.sendEachForMulticast({
        tokens: fcmTokens,
        ...this.toMessagePayload(payload),
      });
      this.logger.debug(
        `FCM multicast complete: success=${response.successCount}, failure=${response.failureCount}`,
      );
    } catch (error) {
      this.logger.error('FCM sendToTokens failed', error as Error);
      throw error;
    }
  }

  async sendToTopic(topic: string, payload: FcmPayload): Promise<void> {
    const messaging = this.getMessaging();
    if (!messaging) return;

    try {
      await messaging.send({
        topic,
        ...this.toMessagePayload(payload),
      });
      this.logger.debug(`FCM sent to topic ${topic}`);
    } catch (error) {
      this.logger.error(
        `FCM sendToTopic failed for topic=${topic}`,
        error as Error,
      );
      throw error;
    }
  }
}
