import { WebSocketGateway, WebSocketServer, OnGatewayConnection, SubscribeMessage, MessageBody, ConnectedSocket } from '@nestjs/websockets';
import { Server, Socket } from 'socket.io';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import { PrismaService } from '../../prisma/prisma.service.js';

@WebSocketGateway({ namespace: '/orders', cors: { origin: '*' } })
export class OrdersGateway implements OnGatewayConnection {
  @WebSocketServer()
  server: Server;

  constructor(
    private readonly jwtService: JwtService,
    private readonly config: ConfigService,
    private readonly prisma: PrismaService,
  ) {}

  async handleConnection(client: Socket) {
    try {
      const token = client.handshake.auth?.token;
      if (!token) { client.disconnect(); return; }
      const payload = this.jwtService.verify(token, {
        secret: this.config.getOrThrow<string>('JWT_SECRET'),
      });
      client.data.userId = payload.sub;
      // Auto-join the user's personal room so status updates arrive immediately
      // without waiting for a separate join_my_orders message from the client.
      client.join(`user_orders:${payload.sub}`);
    } catch {
      client.disconnect();
    }
  }

  @SubscribeMessage('join_order')
  async handleJoinOrder(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { order_id: string },
  ) {
    const userId = client.data.userId;
    if (!userId || !data?.order_id) return;
    const order = await this.prisma.order.findUnique({
      where: { id: data.order_id },
      select: { user_id: true },
    });
    if (!order || order.user_id !== userId) return;
    client.join(`order:${data.order_id}`);
  }

  /** Subscribe the customer socket to list-level updates (new order, status changes). */
  @SubscribeMessage('join_my_orders')
  handleJoinMyOrders(@ConnectedSocket() client: Socket) {
    const userId = client.data.userId as string | undefined;
    if (!userId) return;
    client.join(`user_orders:${userId}`);
  }

  /** Notify the user's apps to refresh the "My orders" list without polling. */
  emitMyOrdersRefresh(userId: string) {
    this.server.to(`user_orders:${userId}`).emit('my_orders_refresh', {
      at: new Date().toISOString(),
    });
  }

  emitOrderAccepted(orderId: string, payload: any) {
    this.server.to(`order:${orderId}`).emit('order_accepted', payload);
  }
  emitOrderRejected(orderId: string, payload: any) {
    this.server.to(`order:${orderId}`).emit('order_rejected', payload);
  }
  emitOrderStatusUpdate(orderId: string, payload: any) {
    this.server.to(`order:${orderId}`).emit('order_status_update', payload);
  }
  emitEtaUpdated(orderId: string, payload: any) {
    this.server.to(`order:${orderId}`).emit('eta_updated', payload);
  }
  emitOrderEdited(orderId: string, payload: any) {
    this.server.to(`order:${orderId}`).emit('order_edited', payload);
  }
  emitOrderCancelledByAdmin(orderId: string, payload: any) {
    this.server.to(`order:${orderId}`).emit('order_cancelled_by_admin', payload);
  }
}
