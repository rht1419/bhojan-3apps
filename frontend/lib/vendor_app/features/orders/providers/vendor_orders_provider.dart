import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/realtime_connection_banner.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_model.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/services/vendor_order_service.dart';
import 'package:bhojan_frontend/core/realtime/vendor_socket_service.dart';

class VendorOrdersState {
  final List<VendorOrderModel> orders;
  final RealtimeStatus connectionStatus;
  final bool hasNewOrder;
  final int maxCapacity;
  final int currentCapacity;
  final bool isAcceptingOrders;
  final int maxOrdersPerHour;
  final int maxParallelPreparing;

  VendorOrdersState({
    required this.orders,
    this.connectionStatus = RealtimeStatus.connected,
    this.hasNewOrder = false,
    this.maxCapacity = 20,
    this.currentCapacity = 0,
    this.isAcceptingOrders = true,
    this.maxOrdersPerHour = 50,
    this.maxParallelPreparing = 10,
  });

  VendorOrdersState copyWith({
    List<VendorOrderModel>? orders,
    RealtimeStatus? connectionStatus,
    bool? hasNewOrder,
    int? maxCapacity,
    int? currentCapacity,
    bool? isAcceptingOrders,
    int? maxOrdersPerHour,
    int? maxParallelPreparing,
  }) {
    return VendorOrdersState(
      orders: orders ?? this.orders,
      connectionStatus: connectionStatus ?? this.connectionStatus,
      hasNewOrder: hasNewOrder ?? this.hasNewOrder,
      maxCapacity: maxCapacity ?? this.maxCapacity,
      currentCapacity: currentCapacity ?? this.currentCapacity,
      isAcceptingOrders: isAcceptingOrders ?? this.isAcceptingOrders,
      maxOrdersPerHour: maxOrdersPerHour ?? this.maxOrdersPerHour,
      maxParallelPreparing: maxParallelPreparing ?? this.maxParallelPreparing,
    );
  }
}

final vendorOrdersProvider =
    StateNotifierProvider<VendorOrdersNotifier, AsyncValue<VendorOrdersState>>(
  (ref) => VendorOrdersNotifier(ref),
);

class VendorOrdersNotifier
    extends StateNotifier<AsyncValue<VendorOrdersState>> {
  final Ref _ref;
  Timer? _undoTimer;
  Timer? _autoRefreshTimer;
  Timer? _safetyRefreshTimer;
  StreamSubscription<VendorSocketMessage>? _socketSub;

  String? _lastActionOrderId;
  OpsOrderStatus? _lastActionPreviousStatus;

  VendorOrdersNotifier(this._ref) : super(const AsyncValue.loading()) {
    _loadInitial();
  }

  // ── Initialisation ────────────────────────────────────────────

  Future<void> _loadInitial() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final orders = await _ref.read(vendorOrderServiceProvider).listOrders();
      final capacity = await _safeGetCapacity();
      return VendorOrdersState(
        orders: _sortWithPriorityFirst(orders),
        connectionStatus: RealtimeStatus.reconnecting,
        currentCapacity: capacity['current_active'] as int? ?? 0,
        maxCapacity: capacity['max_capacity'] as int? ?? 20,
        isAcceptingOrders: capacity['is_accepting_orders'] as bool? ?? true,
      );
    });
    _connectSocket();
    _startAutoRefresh();
  }

  void _startAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (!state.hasValue) return;
      final status = state.value!.connectionStatus;
      // Fast poll when disconnected; slow safety-net poll even when connected
      // so any order missed during a socket reconnect gap still appears.
      final isConnected = status == RealtimeStatus.connected;
      if (!isConnected) {
        _doRefreshOrders();
      }
    });
    // 30-second safety-net: catches orders missed during socket reconnect gaps
    _safetyRefreshTimer?.cancel();
    _safetyRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (!state.hasValue) return;
      if (state.value!.connectionStatus == RealtimeStatus.connected) {
        _doRefreshOrders();
      }
    });
  }

  Future<void> _doRefreshOrders() async {
    try {
      final orders = await _ref.read(vendorOrderServiceProvider).listOrders();
      if (state.hasValue) {
        state = AsyncValue.data(
            state.value!.copyWith(orders: _sortWithPriorityFirst(orders)));
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>> _safeGetCapacity() async {
    try {
      return await _ref.read(vendorOrderServiceProvider).getCapacity();
    } catch (_) {
      return {};
    }
  }

  // ── WebSocket ─────────────────────────────────────────────────

  void _connectSocket() {
    final socketService = _ref.read(vendorSocketServiceProvider);
    socketService.connect();

    _socketSub?.cancel();
    _socketSub = socketService.events.listen(
      (msg) {
        try {
          switch (msg.event) {
            case VendorSocketEvent.newOrder:
              _handleNewOrder(msg.data);
              break;
            case VendorSocketEvent.orderCancelled:
              _handleOrderCancelled(msg.data);
              break;
            case VendorSocketEvent.orderEdited:
              _handleOrderEdited(msg.data);
              break;
            case VendorSocketEvent.orderStatusChanged:
              _handleOrderStatusChanged(msg.data);
              break;
            case VendorSocketEvent.orderRushFlagged:
              _handleRushFlagged(msg.data);
              break;
            case VendorSocketEvent.connected:
              _setConnectionStatus(RealtimeStatus.connected);
              _fetchLatestOnReconnect();
              break;
            case VendorSocketEvent.disconnected:
              _setConnectionStatus(RealtimeStatus.offline);
              break;
          }
        } catch (e) {
          // Log and continue — never let a single bad message kill the subscription
          debugPrint('[VendorOrders] socket handler error: $e');
        }
      },
      onError: (e) {
        debugPrint('[VendorOrders] socket stream error: $e');
        // Reconnect after stream error
        Future.delayed(const Duration(seconds: 2), _connectSocket);
      },
    );
  }

  void _handleNewOrder(Map<String, dynamic> data) {
    if (!state.hasValue) return;
    final orderId = data['id'] as String? ?? data['order_id'] as String?;
    try {
      final newOrder = VendorOrderModel.fromJson(data);
      final currentState = state.value!;
      if (currentState.orders.any((o) => o.id == newOrder.id)) return;
      state = AsyncValue.data(currentState.copyWith(
        orders: _sortWithPriorityFirst([newOrder, ...currentState.orders]),
        hasNewOrder: true,
      ));
    } catch (e) {
      debugPrint('[VendorOrders] newOrder inline parse failed: $e');
      if (orderId != null) _fetchAndAddNewOrder(orderId);
    }
  }

  Future<void> _fetchAndAddNewOrder(String orderId) async {
    try {
      final order = await _ref.read(vendorOrderServiceProvider).getOrder(orderId);
      if (!state.hasValue) return;
      final currentState = state.value!;
      if (currentState.orders.any((o) => o.id == orderId)) return;
      state = AsyncValue.data(currentState.copyWith(
        orders: _sortWithPriorityFirst([order, ...currentState.orders]),
        hasNewOrder: true,
      ));
    } catch (e) {
      debugPrint('[VendorOrders] newOrder REST fallback failed: $e');
    }
  }

  void _handleOrderCancelled(Map<String, dynamic> data) {
    final id = data['order_id'] as String?;
    if (id == null) return;
    _updateOrderStatus(id, OpsOrderStatus.cancelled, local: true);
  }

  void _handleOrderEdited(Map<String, dynamic> data) {
    if (!state.hasValue) return;
    final id = data['order_id'] as String?;
    if (id == null) return;
    // Refresh just that order from server
    _refreshOrder(id);
  }

  void _handleOrderStatusChanged(Map<String, dynamic> data) {
    if (!state.hasValue) return;
    final id = data['order_id'] as String?;
    final rawStatus = data['status'] as String?;
    if (id == null || rawStatus == null) return;

    final newStatus = _opsStatusFromString(rawStatus);
    if (newStatus == null) return;

    final currentState = state.value!;
    final exists = currentState.orders.any((o) => o.id == id);
    if (!exists) {
      _fetchAndAddNewOrder(id);
      return;
    }

    final updated = currentState.orders
        .map((o) => o.id == id ? o.copyWith(status: newStatus) : o)
        .toList();
    state = AsyncValue.data(currentState.copyWith(
        orders: _sortWithPriorityFirst(updated)));
  }

  void _handleRushFlagged(Map<String, dynamic> data) {
    if (!state.hasValue) return;
    final id = data['order_id'] as String?;
    if (id == null) return;
    final currentState = state.value!;
    final updated = currentState.orders
        .map((o) => o.id == id ? o.copyWith(isPriority: true) : o)
        .toList();
    state = AsyncValue.data(currentState.copyWith(
      orders: _sortWithPriorityFirst(updated),
    ));
  }

  OpsOrderStatus? _opsStatusFromString(String raw) {
    switch (raw.toUpperCase()) {
      case 'PLACED':
        return OpsOrderStatus.placed;
      case 'ACCEPTED':
        return OpsOrderStatus.accepted;
      case 'PREPARING':
        return OpsOrderStatus.preparing;
      case 'READY':
        return OpsOrderStatus.ready;
      case 'COMPLETED':
        return OpsOrderStatus.completed;
      case 'CANCELLED':
        return OpsOrderStatus.cancelled;
      case 'REJECTED':
        return OpsOrderStatus.rejected;
      default:
        return null;
    }
  }

  Future<void> _refreshOrder(String id) async {
    try {
      final updated = await _ref.read(vendorOrderServiceProvider).getOrder(id);
      if (!state.hasValue) return;
      final currentState = state.value!;
      final orders = currentState.orders
          .map((o) => o.id == id ? updated : o)
          .toList();
      state = AsyncValue.data(currentState.copyWith(
          orders: _sortWithPriorityFirst(orders)));
    } catch (_) {}
  }

  void _setConnectionStatus(RealtimeStatus status) {
    if (!state.hasValue) return;
    state = AsyncValue.data(state.value!.copyWith(connectionStatus: status));
  }

  Future<void> _fetchLatestOnReconnect() async {
    try {
      final orders = await _ref.read(vendorOrderServiceProvider).listOrders();
      if (!state.hasValue) return;
      state = AsyncValue.data(
        state.value!.copyWith(orders: _sortWithPriorityFirst(orders)),
      );
    } catch (e) {
      debugPrint('[VendorOrders] reconnect re-fetch failed: $e');
    }
  }

  // ── Public helpers ────────────────────────────────────────────

  Future<void> refresh() async {
    await _loadInitial();
  }

  void clearNewOrderFlag() {
    if (state.hasValue) {
      state = AsyncValue.data(state.value!.copyWith(hasNewOrder: false));
    }
  }

  static const Map<OpsOrderStatus, OpsOrderStatus> _progressionChain = {
    OpsOrderStatus.placed: OpsOrderStatus.accepted,
    OpsOrderStatus.accepted: OpsOrderStatus.preparing,
    OpsOrderStatus.preparing: OpsOrderStatus.ready,
    OpsOrderStatus.ready: OpsOrderStatus.completed,
  };

  OpsOrderStatus? getNextStatus(OpsOrderStatus current) =>
      _progressionChain[current];

  String getNextActionLabel(OpsOrderStatus current) {
    switch (current) {
      case OpsOrderStatus.placed:
        return 'Accept';
      case OpsOrderStatus.accepted:
        return 'Start Preparing';
      case OpsOrderStatus.preparing:
        return 'Mark Ready';
      case OpsOrderStatus.ready:
        return 'Complete';
      default:
        return '';
    }
  }

  // ── Order progression ─────────────────────────────────────────

  /// Advances an order to its next status. Returns an error string or null.
  String? advanceOrder(String id) {
    if (!state.hasValue) return 'State unavailable';
    final matches = state.value!.orders.where((o) => o.id == id);
    if (matches.isEmpty) return 'Order no longer available.';
    final order = matches.first;
    final next = getNextStatus(order.status);
    if (next == null) {
      return 'Order is already in a terminal state (${order.status.name}).';
    }

    // Only update undo snapshot if it's a different order, or no undo is pending
    if (_lastActionOrderId != id) {
      _lastActionOrderId = id;
      _lastActionPreviousStatus = order.status;
    }
    _undoTimer?.cancel();
    _undoTimer = Timer(const Duration(seconds: 5), () {
      _lastActionOrderId = null;
      _lastActionPreviousStatus = null;
    });

    _updateOrderStatus(id, next);
    return null;
  }

  bool get canUndo =>
      _lastActionOrderId != null && _lastActionPreviousStatus != null;
  String? get undoOrderId => _lastActionOrderId;

  void undoLastAction() {
    if (_lastActionOrderId != null && _lastActionPreviousStatus != null) {
      _updateOrderStatus(_lastActionOrderId!, _lastActionPreviousStatus!);
      _undoTimer?.cancel();
      _lastActionOrderId = null;
      _lastActionPreviousStatus = null;
    }
  }

  // ── Direct status actions ─────────────────────────────────────

  void acceptOrder(String id, {int etaMins = 15}) =>
      _updateOrderStatus(id, OpsOrderStatus.accepted, etaMins: etaMins);
  void rejectOrder(String id, {String? reason}) =>
      _updateOrderStatus(id, OpsOrderStatus.rejected, reason: reason ?? 'Rejected by vendor');

  Future<bool> rejectOrderWithFeedback(String id, {String? reason}) async {
    try {
      await _ref.read(vendorOrderServiceProvider).updateStatus(
        id,
        status: 'REJECTED',
        reason: reason ?? 'Rejected by vendor',
      );
      _updateOrderStatus(id, OpsOrderStatus.rejected, local: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  void startPreparing(String id) => _updateOrderStatus(id, OpsOrderStatus.preparing);
  void markReady(String id) => _updateOrderStatus(id, OpsOrderStatus.ready);
  void completeOrder(String id) => _updateOrderStatus(id, OpsOrderStatus.completed);

  Future<void> refreshOrderById(String id) => _refreshOrder(id);

  Future<bool> setRushFlag(String orderId) async {
    if (!state.hasValue) return false;
    try {
      await _ref.read(vendorOrderServiceProvider).setRushFlag(orderId);
      _handleRushFlagged({'order_id': orderId});
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> editOrderById(
    String id, {
    List<Map<String, dynamic>>? updateItems,
    List<String>? removeItemIds,
    required String reason,
  }) async {
    try {
      await _ref.read(vendorOrderServiceProvider).editOrder(
        id,
        updateItems: updateItems,
        removeItemIds: removeItemIds,
        reason: reason,
      );
      await _refreshOrder(id);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _updateOrderStatus(
    String id,
    OpsOrderStatus newStatus, {
    bool local = false,
    int? etaMins,
    String? reason,
    BuildContext? context,
  }) {
    if (!state.hasValue) return;
    final currentState = state.value!;

    // Optimistic local update
    final updated = currentState.orders
        .map((o) => o.id == id ? o.copyWith(status: newStatus) : o)
        .toList();
    state = AsyncValue.data(currentState.copyWith(
        orders: _sortWithPriorityFirst(updated)));

    if (newStatus == OpsOrderStatus.completed ||
        newStatus == OpsOrderStatus.rejected ||
        newStatus == OpsOrderStatus.cancelled ||
        newStatus == OpsOrderStatus.accepted) {
      Future.microtask(() => refreshCapacity());
    }

    if (!local) {
      // Persist to backend (fire-and-forget; errors revert local state)
      _ref
          .read(vendorOrderServiceProvider)
          .updateStatus(
            id,
            status: newStatus.name.toUpperCase(),
            etaMins: etaMins,
            reason: reason,
          )
          .catchError((_) {
        // Revert on failure
        if (state.hasValue) {
          final reverted = state.value!.orders
              .map((o) => o.id == id
                  ? o.copyWith(
                      status: _lastActionPreviousStatus ?? OpsOrderStatus.placed)
                  : o)
              .toList();
          state = AsyncValue.data(state.value!.copyWith(
              orders: _sortWithPriorityFirst(reverted)));
        }
        if (context != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Action failed. Please try again.'), backgroundColor: Colors.red),
          );
        }
      });
    }
  }

  // ── Bulk operations ───────────────────────────────────────────

  Future<void> bulkAcceptOrders(List<String> ids, String eta) async {
    if (!state.hasValue) return;
    final etaMins = int.tryParse(eta.replaceAll(RegExp(r'[^0-9]'), '')) ?? 15;

    try {
      final result = await _ref
          .read(vendorOrderServiceProvider)
          .bulkAccept(ids, etaMins);

      final successIds =
          ((result['data']?['accepted'] as List?) ?? []).cast<String>();
      final failedIds =
          ((result['data']?['failed'] as List?) ?? []).cast<String>();

      final currentState = state.value!;
      final updated = currentState.orders.map((o) {
        if (!ids.contains(o.id)) return o;
        if (failedIds.contains(o.id)) {
          return o.copyWith(bulkErrorMessage: 'Failed to accept');
        }
        if (successIds.contains(o.id)) {
          return o.copyWith(
              status: OpsOrderStatus.accepted,
              eta: eta,
              bulkErrorMessage: null);
        }
        return o;
      }).toList();
      state = AsyncValue.data(currentState.copyWith(
          orders: _sortWithPriorityFirst(updated)));
      Future.microtask(() => refreshCapacity());
    } catch (_) {
      // Surface error without losing state
    }
  }

  Future<Map<String, dynamic>> batchUpdateStatusByItem(
    String itemName,
    OpsOrderStatus targetStatus,
  ) async {
    if (!state.hasValue) return {'success': false, 'error': 'State unavailable'};

    final matchingIds = state.value!.orders
        .where((o) =>
            o.items.any((i) => i.name == itemName) &&
            _isValidTransition(o.status, targetStatus))
        .map((o) => o.id)
        .toList();

    if (matchingIds.isEmpty) {
      return {'success': true, 'updatedCount': 0, 'failedIds': []};
    }

    try {
      final result = await _ref.read(vendorOrderServiceProvider).updateBatchStatus(
            itemId: itemName,
            orderIds: matchingIds,
            status: targetStatus.name.toUpperCase(),
          );

      final successIds =
          ((result['data']?['updated'] as List?) ?? matchingIds).cast<String>();
      final failedIds =
          ((result['data']?['failed'] as List?) ?? <String>[]).cast<String>();

      final currentState = state.value!;
      final updated = currentState.orders.map((o) {
        if (successIds.contains(o.id)) return o.copyWith(status: targetStatus);
        return o;
      }).toList();
      state = AsyncValue.data(currentState.copyWith(
          orders: _sortWithPriorityFirst(updated)));

      return {
        'success': true,
        'updatedCount': successIds.length,
        'failedIds': failedIds,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ── Capacity & limits ─────────────────────────────────────────

  Future<void> toggleAcceptingOrders(bool value) async {
    if (!state.hasValue) return;
    state = AsyncValue.data(state.value!.copyWith(isAcceptingOrders: value));
    try {
      await _ref
          .read(vendorOrderServiceProvider)
          .toggleAcceptingOrders(value);
    } catch (_) {
      // Revert
      state = AsyncValue.data(state.value!.copyWith(isAcceptingOrders: !value));
    }
  }

  Future<void> updateOrderLimits({
    required int maxPerHour,
    required int maxParallel,
  }) async {
    if (!state.hasValue) return;
    await _ref.read(vendorOrderServiceProvider).updateOrderLimits(
          maxPerHour: maxPerHour,
          maxParallel: maxParallel,
        );
    state = AsyncValue.data(state.value!.copyWith(
      maxOrdersPerHour: maxPerHour,
      maxParallelPreparing: maxParallel,
    ));
  }

  Future<void> refreshCapacity() async {
    if (!state.hasValue) return;
    try {
      final capacity = await _ref.read(vendorOrderServiceProvider).getCapacity();
      state = AsyncValue.data(state.value!.copyWith(
        currentCapacity: capacity['current_active'] as int? ?? state.value!.currentCapacity,
        maxCapacity: capacity['max_capacity'] as int? ?? state.value!.maxCapacity,
        isAcceptingOrders:
            capacity['is_accepting_orders'] as bool? ?? state.value!.isAcceptingOrders,
      ));
    } catch (_) {}
  }

  // ── Helpers ───────────────────────────────────────────────────

  bool _isValidTransition(OpsOrderStatus current, OpsOrderStatus target) {
    if (current == target) { return false; }
    if (current == OpsOrderStatus.completed ||
        current == OpsOrderStatus.rejected ||
        current == OpsOrderStatus.cancelled) { return false; }
    return target.index > current.index;
  }

  List<VendorOrderModel> _sortWithPriorityFirst(List<VendorOrderModel> orders) {
    final sorted = [...orders];
    sorted.sort((a, b) {
      if (a.isPriority == b.isPriority) {
        return a.createdAt.compareTo(b.createdAt);
      }
      return a.isPriority ? -1 : 1;
    });
    return sorted;
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    _autoRefreshTimer?.cancel();
    _safetyRefreshTimer?.cancel();
    _socketSub?.cancel();
    super.dispose();
  }
}
