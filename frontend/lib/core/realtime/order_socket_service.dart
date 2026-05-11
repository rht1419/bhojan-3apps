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
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  final Set<String> _joinedOrderIds = {};
  bool _joinMyOrders = false;

  OrderSocketService(this._storage);

  Stream<OrderSocketMessage> get events => _controller.stream;
  bool get isConnected => _connected;

  void _replayRoomJoins() {
    if (_socket == null || !_socket!.connected) return;
    for (final id in _joinedOrderIds) {
      _socket!.emit('join_order', {'order_id': id});
    }
    if (_joinMyOrders) {
      _socket!.emit('join_my_orders', {});
    }
  }

  Future<void> connect() async {
    if (_socket?.connected == true) {
      _replayRoomJoins();
      return;
    }

    _socket?.dispose();
    _socket = null;
    _connected = false;

    final token = await _storage.read(key: 'access_token');
    if (token == null) return;

    _socket = sio.io(
      '${AppConfig.apiBaseUrl}/orders',
      sio.OptionBuilder()
          // Polling fallback matches vendor app — some mobile networks block pure WebSocket.
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );

    _socket!.onConnect((_) {
      _connected = true;
      _reconnectAttempts = 0;
      _emit(OrderSocketEvent.connected, {});
      _replayRoomJoins();
    });

    _socket!.on('connect_error', (_) {
      _connected = false;
      _emit(OrderSocketEvent.disconnected, {});
      _scheduleReconnect();
    });

    _socket!.onDisconnect((_) async {
      _connected = false;
      _emit(OrderSocketEvent.disconnected, {});
      _scheduleReconnect();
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
    if (_socket?.connected == true) return;
    final token = await _storage.read(key: 'access_token');
    if (token == null) return;
    _socket?.auth = {'token': token};
    _socket?.connect();
  }

  void _scheduleReconnect() {
    if (_reconnectTimer?.isActive == true) return;
    final delaySeconds = (_reconnectAttempts + 1).clamp(1, 5);
    _reconnectAttempts = (_reconnectAttempts + 1).clamp(0, 5);
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      reconnect();
    });
  }

  void disconnect() {
    _reconnectTimer?.cancel();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _connected = false;
  }

  void dispose() {
    _joinedOrderIds.clear();
    _joinMyOrders = false;
    disconnect();
    _controller.close();
  }

  void _emit(OrderSocketEvent event, Map<String, dynamic> data) {
    if (!_controller.isClosed) _controller.add(OrderSocketMessage(event, data));
  }

  Map<String, dynamic> _toMap(dynamic raw) {
    var data = raw;
    if (data is List && data.isNotEmpty) data = data.first;
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return {};
  }
}

final orderSocketServiceProvider = Provider<OrderSocketService>((ref) {
  const storage = FlutterSecureStorage();
  final service = OrderSocketService(storage);
  ref.onDispose(service.dispose);
  return service;
});
