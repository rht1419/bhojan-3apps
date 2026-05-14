import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;
import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import '../config/app_config.dart';
import '../utils/storage_service.dart';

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
/// Auth (Option A): JWT from [StorageService] sent in handshake `auth: {token}`.
/// Backend WsJwtGuard reads client.handshake.auth.token — no extra endpoint needed.
class VendorSocketService {
  final StorageService _storage;
  final ApiClient _apiClient;
  final _controller = StreamController<VendorSocketMessage>.broadcast();

  sio.Socket? _socket;
  bool _connected = false;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 8;

  VendorSocketService(this._storage, this._apiClient);

  Stream<VendorSocketMessage> get events => _controller.stream;
  bool get isConnected => _connected;

  Future<void> connect() async {
    if (_socket?.connected == true) {
      _emit(VendorSocketEvent.connected, {});
      return;
    }

    _socket?.dispose();
    _socket = null;
    _connected = false;

    final token = await _storage.getAccessToken();
    if (token == null) {
      _emit(VendorSocketEvent.disconnected, {});
      _scheduleReconnect();
      return;
    }

    final baseUrl = AppConfig.socketBaseUrl;

    _socket = sio.io(
      '$baseUrl/vendor',
      sio.OptionBuilder()
          // Polling fallback helps reverse proxies / mobile networks where pure websocket fails.
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': token})
          .disableAutoConnect()
          // Disable Socket.IO's built-in reconnect — it reuses the original (possibly
          // expired) token. Our reconnect() refreshes the token before reconnecting.
          .disableReconnection()
          .build(),
    );

    _socket!.onConnect((_) {
      _connected = true;
      _reconnectAttempts = 0;
      _emit(VendorSocketEvent.connected, {});
    });

    _socket!.on('connect_error', (_) {
      _connected = false;
      _emit(VendorSocketEvent.disconnected, {});
      _scheduleReconnect();
    });

    _socket!.onDisconnect((_) async {
      _connected = false;
      _emit(VendorSocketEvent.disconnected, {});
      _scheduleReconnect();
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
    if (_socket?.connected == true) return;
    try {
      await _apiClient.get(ApiEndpoints.getProfile);
    } catch (_) {
      // Best effort: interceptor may refresh token or clear session.
    }
    await connect();
  }

  void _scheduleReconnect() {
    if (_reconnectTimer?.isActive == true ||
        _reconnectAttempts >= _maxReconnectAttempts) {
      return;
    }
    _reconnectAttempts += 1;
    final delaySeconds = _reconnectAttempts > 5 ? 5 : _reconnectAttempts;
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
  final storage = StorageService.instance;
  final apiClient = ApiClient.withDefaultInterceptors(storage);
  final service = VendorSocketService(storage, apiClient);
  ref.onDispose(service.dispose);
  return service;
});




