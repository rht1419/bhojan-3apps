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
  // #region agent log
  private debugLog(hypothesisId: string, message: string, data: Record<string, unknown> = {}) {
    fetch('http://127.0.0.1:7553/ingest/b6478067-37c7-4bb5-a9c3-dc36a519c469', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Debug-Session-Id': '5d9a04' },
      body: JSON.stringify({
        sessionId: '5d9a04',
        runId: 'vendor-live-order-initial',
        hypothesisId,
        location: 'backend/src/vendor/gateways/vendor.gateway.ts',
        message,
        data,
        timestamp: Date.now(),
      }),
    }).catch(() => {});
  }
  // #endregion

  constructor(
    private readonly jwtService: JwtService,
    private readonly config: ConfigService,
    private readonly prisma: PrismaService,
  ) {}

  async handleConnection(client: Socket) {
    try {
      const token = client.handshake.auth?.token;
      if (!token) {
        // #region agent log
        this.debugLog('H2', 'vendor socket rejected: missing token', { clientId: client.id });
        // #endregion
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
        // #region agent log
        this.debugLog('H2', 'vendor socket rejected: vendor profile missing', { clientId: client.id, userId });
        // #endregion
        this.logger.warn(`[vendor-ws] Client ${client.id} rejected: no vendor profile for user ${userId}`);
        client.disconnect();
        return;
      }

      const room = `vendor:${vendorProfile.id}`;
      client.join(room);
      // #region agent log
      this.debugLog('H2', 'vendor socket joined room', { clientId: client.id, room, vendorProfileId: vendorProfile.id });
      // #endregion
      this.logger.log(`[vendor-ws] Client ${client.id} joined room ${room}`);
    } catch (error) {
      // #region agent log
      this.debugLog('H2', 'vendor socket rejected: jwt verify/connection error', {
        clientId: client.id,
        error: (error as Error).message,
      });
      // #endregion
      this.logger.error(`[vendor-ws] Client ${client.id} rejected: ${(error as Error).message}`);
      client.disconnect();
    }
  }

  emitNewOrder(vendorProfileId: string, order: any) {
    const room = `vendor:${vendorProfileId}`;
    let roomSize = 0;
    
    // Safely get room size without accessing adapter directly
    try {
      const adapter = this.server.sockets.adapter;
      if (adapter && adapter.rooms) {
        const roomSockets = adapter.rooms.get(room);
        roomSize = roomSockets ? roomSockets.size : 0;
      }
    } catch (error) {
      // If we can't get room size, just continue with 0
      this.logger.warn(`[vendor-ws] Could not get room size for ${room}: ${error.message}`);
    }
    
    // #region agent log
    this.debugLog('H1', 'emit new_order to vendor room', {
      room,
      roomSize,
      orderId: order?.id ?? order?.order_id ?? null,
      orderNumber: order?.order_number ?? null,
    });
    // #endregion
    this.server.to(room).emit('new_order', order);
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
