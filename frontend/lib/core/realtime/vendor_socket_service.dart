import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;
import '../config/app_config.dart';

enum VendorSocketEvent {
  newOrder,
  orderCancelled,
  orderEdited,
  orderStatusChanged,
  orderRushFlagged,
  connected,
  disconnected,
}

class VendorSocketMessage {
  final VendorSocketEvent event;
  final Map<String, dynamic> data;

  VendorSocketMessage(this.event, this.data);
}

/// Socket.IO client for the backend /vendor namespace.
///
/// Auth (Option A): JWT from secure storage sent in handshake `auth: {token}`.
/// Backend WsJwtGuard reads client.handshake.auth.token — no extra endpoint needed.
class VendorSocketService {
  final FlutterSecureStorage _storage;
  final _controller = StreamController<VendorSocketMessage>.broadcast();

  sio.Socket? _socket;
  bool _connected = false;

  VendorSocketService(this._storage);

  Stream<VendorSocketMessage> get events => _controller.stream;
  bool get isConnected => _connected;

  Future<void> connect() async {
    if (_connected) return;

    final token = await _storage.read(key: 'access_token');
    if (token == null) return;

    final baseUrl = AppConfig.apiBaseUrl;

    _socket = sio.io(
      '$baseUrl/vendor',
      sio.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );

    _socket!.onConnect((_) {
      _connected = true;
      _emit(VendorSocketEvent.connected, {});
    });

    _socket!.onDisconnect((_) async {
      _connected = false;
      _emit(VendorSocketEvent.disconnected, {});
      // Wait briefly then reconnect with latest token (handles JWT expiry)
      await Future.delayed(const Duration(seconds: 3));
      await reconnect();
    });

    _socket!.on('new_order', (data) {
      _emit(VendorSocketEvent.newOrder, _toMap(data));
    });

    _socket!.on('order_cancelled', (data) {
      _emit(VendorSocketEvent.orderCancelled, _toMap(data));
    });

    _socket!.on('order_edited', (data) {
      _emit(VendorSocketEvent.orderEdited, _toMap(data));
    });

    _socket!.on('order_status_changed', (data) {
      _emit(VendorSocketEvent.orderStatusChanged, _toMap(data));
    });

    _socket!.on('order_rush_flagged', (data) {
      _emit(VendorSocketEvent.orderRushFlagged, _toMap(data));
    });

    _socket!.connect();
  }

  Future<void> reconnect() async {
    final newToken = await _storage.read(key: 'access_token');
    if (newToken == null) {
      // Token not yet available — retry once after 3 seconds
      await Future.delayed(const Duration(seconds: 3));
      final retryToken = await _storage.read(key: 'access_token');
      if (retryToken == null) return; // Still null — user likely logged out
      _socket?.auth = {'token': retryToken};
    } else {
      _socket?.auth = {'token': newToken};
    }
    _socket?.connect();
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _connected = false;
  }

  void dispose() {
    disconnect();
    _controller.close();
  }

  void _emit(VendorSocketEvent event, Map<String, dynamic> data) {
    if (!_controller.isClosed) {
      _controller.add(VendorSocketMessage(event, data));
    }
  }

  Map<String, dynamic> _toMap(dynamic raw) {
    // Socket.IO sometimes wraps payloads as [data]
    var data = raw;
    if (data is List && data.isNotEmpty) data = data.first;
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return {};
  }
}

final vendorSocketServiceProvider = Provider<VendorSocketService>((ref) {
  const storage = FlutterSecureStorage();
  final service = VendorSocketService(storage);
  ref.onDispose(service.dispose);
  return service;
});
