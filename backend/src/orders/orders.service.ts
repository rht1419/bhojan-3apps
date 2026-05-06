import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { OrdersGateway } from './gateways/orders.gateway.js';
import { PlaceOrderDto } from './dto/place-order.dto.js';
import { EditOrderDto } from './dto/edit-order.dto.js';
import { CancelOrderDto } from './dto/cancel-order.dto.js';

@Injectable()
export class OrdersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ordersGateway: OrdersGateway,
  ) {}

  async placeOrder(dto: PlaceOrderDto) {
    // TODO: implement EP-108
    // 1. Validate CartSession ACTIVE + belongs to user
    // 2. Re-validate item availability
    // 3. Compute subtotal → tax → discount → subsidy → total
    // 4. Create Order + OrderItems + OrderStatusHistory
    // 5. Mark CartSession CHECKED_OUT, cancel abandonment job
    // 6. Debit UserWallet if WALLET/SPLIT
    // 7. Emit new_order via ordersGateway to vendor room
    // 8. Enqueue order-dispatch + communication-email
  }

  // Exposed for recurring-orders processor (Nandan)
  async createOrder(payload: any) {
    // TODO: shared order creation logic called by recurring orders processor
  }

  async listOrders(query: any) {
    // TODO: implement EP-109
  }

  async getOrder(id: string) {
    // TODO: implement EP-110
  }

  async editOrder(id: string, dto: EditOrderDto) {
    // TODO: implement EP-111
    // Gate: status = PLACED only
    // Create OrderEditHistory snapshot
  }

  async cancelOrder(id: string, dto: CancelOrderDto) {
    // TODO: implement EP-112
    // Gate: status = PLACED only
    // Create Refund + enqueue refund-processing if paid
    // Emit order_cancelled to vendor room
  }

  async trackOrder(id: string) {
    // TODO: implement EP-113
  }

  async rateOrder(id: string, dto: any) {
    // TODO: implement EP-114
    // Gate: status = COMPLETED, no existing rating for order_id
  }
}
