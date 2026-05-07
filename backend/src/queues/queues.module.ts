import { Module } from '@nestjs/common';
import { BullModule } from '@nestjs/bull';
import { PrismaModule } from '../prisma/prisma.module.js';
import { NotificationsModule } from '../notifications/notifications.module.js';
import { OrdersModule } from '../orders/orders.module.js';
import { VendorOrdersModule } from '../vendor/vendor-orders/vendor-orders.module.js';

import { OrderDispatchProcessor } from './order-dispatch.processor.js';
import { OrderStatusChangeProcessor } from './order-status-change.processor.js';
import { RefundProcessingProcessor } from './refund-processing.processor.js';
import { CartAbandonmentProcessor } from './cart-abandonment.processor.js';
import { NotificationFanoutProcessor } from './notification-fanout.processor.js';
import { CommunicationEmailProcessor } from './communication-email.processor.js';
import { CommunicationSmsProcessor } from './communication-sms.processor.js';
import { InventorySyncProcessor } from './inventory-sync.processor.js';
import { VendorPreOrderAlertProcessor } from './vendor-pre-order-alert.processor.js';
import { RecurringOrdersProcessor } from './recurring-orders.processor.js';
import { VendorAutoStatusProcessor } from './vendor-auto-status.processor.js';

const QUEUES = [
  'order-dispatch',
  'order-status-change',
  'refund-processing',
  'cart-abandonment',
  'notification-fanout',
  'communication-email',
  'communication-sms',
  'inventory-sync',
  'vendor-pre-order-alert',
  'recurring-orders',
  'vendor-auto-status',
];

@Module({
  imports: [
    PrismaModule,
    NotificationsModule,
    OrdersModule,
    VendorOrdersModule,
    ...QUEUES.map((name) => BullModule.registerQueue({ name })),
  ],
  providers: [
    OrderDispatchProcessor,
    OrderStatusChangeProcessor,
    RefundProcessingProcessor,
    CartAbandonmentProcessor,
    NotificationFanoutProcessor,
    CommunicationEmailProcessor,
    CommunicationSmsProcessor,
    InventorySyncProcessor,
    VendorPreOrderAlertProcessor,
    RecurringOrdersProcessor,
    VendorAutoStatusProcessor,
  ],
})
export class QueuesModule {}
