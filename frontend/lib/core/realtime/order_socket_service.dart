import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;
import '../config/app_config.dart';

enum OrderSocketEvent {
  orderEdited,
  orderAccepted,
  orderRejected,
  orderStatusUpdate,
  etaUpdated,
  orderCancelledByAdmin,
  myOrdersRefresh,
  connected,
  disconnected,
}

class OrderSocketMessage {
  final OrderSocketEvent event;
  final Map<String, dynamic> data;
  OrderSocketMessage(this.event, this.data);
}

class OrderSocketService {
  final FlutterSecureStorage _storage;
  final _controller = StreamController<OrderSocketMessage>.broadcast();

  sio.Socket? _socket;
  bool _connected = false;
  final Set<String> _joinedOrderIds = {};
  bool _joinMyOrders = false;

  OrderSocketService(this._storage);

  Stream<OrderSocketMessage> get events => _controller.stream;
  bool get isConnected => _connected;

  Future<void> connect() async {
    if (_connected) return;
    final token = await _storage.read(key: 'access_token');
    if (token == null) return;

    _socket = sio.io(
      '${AppConfig.apiBaseUrl}/orders',
      sio.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );

    _socket!.onConnect((_) {
      _connected = true;
      _emit(OrderSocketEvent.connected, {});
      for (final id in _joinedOrderIds) {
        _socket?.emit('join_order', {'order_id': id});
      }
      if (_joinMyOrders) {
        _socket?.emit('join_my_orders', {});
      }
    });

    _socket!.onDisconnect((_) async {
      _connected = false;
      _emit(OrderSocketEvent.disconnected, {});
      await Future.delayed(const Duration(seconds: 3));
      await reconnect();
    });

    _socket!.on('order_status_update', (data) =>
        _emit(OrderSocketEvent.orderStatusUpdate, _toMap(data)));
    _socket!.on('order_edited', (data) =>
        _emit(OrderSocketEvent.orderEdited, _toMap(data)));
    _socket!.on('order_accepted', (data) =>
        _emit(OrderSocketEvent.orderAccepted, _toMap(data)));
    _socket!.on('order_rejected', (data) =>
        _emit(OrderSocketEvent.orderRejected, _toMap(data)));
    _socket!.on('eta_updated', (data) =>
        _emit(OrderSocketEvent.etaUpdated, _toMap(data)));
    _socket!.on('order_cancelled_by_admin', (data) =>
        _emit(OrderSocketEvent.orderCancelledByAdmin, _toMap(data)));
    _socket!.on('my_orders_refresh', (data) =>
        _emit(OrderSocketEvent.myOrdersRefresh, _toMap(data)));

    _socket!.connect();
  }

  void joinOrder(String orderId) {
    _joinedOrderIds.add(orderId);
    _socket?.emit('join_order', {'order_id': orderId});
  }

  /// Subscribe to server pushes when this user's order list should refresh.
  void joinMyOrders() {
    _joinMyOrders = true;
    _socket?.emit('join_my_orders', {});
  }

  Future<void> reconnect() async {
    final token = await _storage.read(key: 'access_token');
    if (token == null) return;
    _socket?.auth = {'token': token};
    _socket?.connect();
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _connected = false;
  }

  void dispose() {
    _joinedOrderIds.clear();
    disconnect();
    _controller.close();
  }

  void _emit(OrderSocketEvent event, Map<String, dynamic> data) {
    if (!_controller.isClosed) _controller.add(OrderSocketMessage(event, data));
  }

  Map<String, dynamic> _toMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return {};
  }
}

final orderSocketServiceProvider = Provider<OrderSocketService>((ref) {
  const storage = FlutterSecureStorage();
  final service = OrderSocketService(storage);
  ref.onDispose(service.dispose);
  return service;
});
