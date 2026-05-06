import { WebSocketGateway, WebSocketServer } from '@nestjs/websockets';
import { Server } from 'socket.io';

// Namespace: /vendor — vendor-facing real-time events
// Room pattern: vendor:{vendor_profile_id}
//
// Events emitted:
//   new_order          → full order object
//   order_cancelled    → { order_id, order_number, cancel_reason }
//   order_edited       → { order_id, order_number }
//   priority_requested → { order_id, order_number, reason }

@WebSocketGateway({ namespace: '/vendor', cors: { origin: '*' } })
export class VendorGateway {
  @WebSocketServer()
  server: Server;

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
