import { WebSocketGateway, WebSocketServer, OnGatewayConnection } from '@nestjs/websockets';
import { Server, Socket } from 'socket.io';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import { PrismaService } from '../../prisma/prisma.service.js';

// Namespace: /vendor — vendor-facing real-time events
// Room pattern: vendor:{vendor_profile_id}
//
// Events emitted:
//   new_order          → full order object
//   order_cancelled    → { order_id, order_number, cancel_reason }
//   order_edited       → { order_id, order_number }
//   priority_requested → { order_id, order_number, reason }

@WebSocketGateway({ namespace: '/vendor', cors: { origin: '*' } })
export class VendorGateway implements OnGatewayConnection {
  @WebSocketServer()
  server!: Server;

  constructor(
    private readonly jwtService: JwtService,
    private readonly config: ConfigService,
    private readonly prisma: PrismaService,
  ) {}

  async handleConnection(client: Socket) {
    try {
      const token = client.handshake.auth?.token;
      if (!token) {
        client.disconnect();
        return;
      }

      const payload = this.jwtService.verify(token, {
        secret: this.config.getOrThrow<string>('JWT_SECRET'),
      });
      const userId = payload.sub;
      
      const vendorProfile = await this.prisma.vendorProfile.findUnique({
        where: { user_id: userId }
      });
      
      if (!vendorProfile) {
        client.disconnect();
        return;
      }
      
      client.join(`vendor:${vendorProfile.id}`);
    } catch (error) {
      client.disconnect();
    }
  }

  emitNewOrder(vendorProfileId: string, order: any) {
    this.server.to(`vendor:${vendorProfileId}`).emit('new_order', order);
  }

  emitOrderCancelled(vendorProfileId: string, payload: any) {
    this.server.to(`vendor:${vendorProfileId}`).emit('order_cancelled', payload);
  }

  emitOrderEdited(vendorProfileId: string, payload: any) {
    this.server.to(`vendor:${vendorProfileId}`).emit('order_edited', payload);
  }

  emitPriorityRequested(vendorProfileId: string, payload: any) {
    this.server.to(`vendor:${vendorProfileId}`).emit('priority_requested', payload);
  }
}
