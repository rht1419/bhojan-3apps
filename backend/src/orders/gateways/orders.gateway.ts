import { WebSocketGateway, WebSocketServer } from '@nestjs/websockets';
import { Server } from 'socket.io';

// Namespace: /orders — user-facing real-time events
// Room pattern: order:{order_id}
//
// Events emitted:
//   order_accepted        → { order_id, status, eta_mins, estimated_ready_at }
//   order_rejected        → { order_id, status, reject_reason, refund_initiated }
//   order_status_update   → { order_id, status, ready_at?, completed_at? }
//   eta_updated           → { order_id, eta_mins, estimated_ready_at }
//   order_edited          → { order_id, new_total, items_changed }
//   order_cancelled_by_admin → { order_id, status, reason }

@WebSocketGateway({ namespace: '/orders', cors: { origin: '*' } })
export class OrdersGateway {
  @WebSocketServer()
  server: Server;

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
