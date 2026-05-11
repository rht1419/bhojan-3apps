import { WebSocketGateway, WebSocketServer, OnGatewayConnection } from '@nestjs/websockets';
import { Logger } from '@nestjs/common';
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
//   order_status_changed → { order_id, order_number, status, eta_mins?, estimated_ready_at? }
//   order_rush_flagged  → { order_id, order_number }

@WebSocketGateway({ namespace: '/vendor', cors: { origin: '*' } })
export class VendorGateway implements OnGatewayConnection {
  @WebSocketServer()
  server!: Server;

  private readonly logger = new Logger(VendorGateway.name);

  constructor(
    private readonly jwtService: JwtService,
    private readonly config: ConfigService,
    private readonly prisma: PrismaService,
  ) {}

  async handleConnection(client: Socket) {
    try {
      const token = client.handshake.auth?.token;
      if (!token) {
        this.logger.warn(`[vendor-ws] Client ${client.id} rejected: no token`);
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
        this.logger.warn(`[vendor-ws] Client ${client.id} rejected: no vendor profile for user ${userId}`);
        client.disconnect();
        return;
      }

      const room = `vendor:${vendorProfile.id}`;
      client.join(room);
      this.logger.log(`[vendor-ws] Client ${client.id} joined room ${room}`);
    } catch (error) {
      this.logger.error(`[vendor-ws] Client ${client.id} rejected: ${(error as Error).message}`);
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

  emitOrderStatusChanged(vendorProfileId: string, payload: {
    order_id: string;
    order_number: string;
    status: string;
    eta_mins?: number;
    estimated_ready_at?: Date;
  }) {
    this.server.to(`vendor:${vendorProfileId}`).emit('order_status_changed', payload);
  }

  emitRushFlagged(vendorProfileId: string, payload: { order_id: string; order_number: string }) {
    this.server.to(`vendor:${vendorProfileId}`).emit('order_rush_flagged', payload);
  }
}
