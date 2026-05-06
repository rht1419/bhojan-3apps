import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/realtime_connection_banner.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_model.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_item.dart';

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
    this.currentCapacity = 8,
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

final vendorOrdersProvider = StateNotifierProvider<VendorOrdersNotifier, AsyncValue<VendorOrdersState>>((ref) {
  return VendorOrdersNotifier();
});

class VendorOrdersNotifier extends StateNotifier<AsyncValue<VendorOrdersState>> {
  Timer? _socketTimer;
  Timer? _undoTimer;
  int _orderCounter = 1000;

  // Undo tracking
  String? _lastActionOrderId;
  OpsOrderStatus? _lastActionPreviousStatus;

  VendorOrdersNotifier() : super(const AsyncValue.loading()) {
    _loadInitial();
  }

  void _loadInitial() async {
    state = const AsyncValue.loading();
    await Future.delayed(const Duration(milliseconds: 800));
    
    final initialOrders = [
      VendorOrderModel(
        id: '0999', 
        createdAt: DateTime.now().subtract(const Duration(minutes: 5)), 
        itemsCount: 3, 
        amount: 450, 
        status: OpsOrderStatus.accepted, 
        orderType: 'Instant', 
        eta: '10m', 
        dietaryTags: ['Veg'],
        items: [
          VendorOrderItem(id: 'i1', name: 'Paneer Butter Masala', quantity: 1, price: 250),
          VendorOrderItem(id: 'i2', name: 'Garlic Naan', quantity: 2, price: 50),
        ],
        subtotal: 350, taxes: 50, deliveryFee: 50,
      ),
      VendorOrderModel(
        id: '0998', 
        createdAt: DateTime.now().subtract(const Duration(minutes: 15)), 
        itemsCount: 1, 
        amount: 150, 
        status: OpsOrderStatus.preparing, 
        orderType: 'Instant', 
        eta: '4m', 
        dietaryTags: ['Non-Veg'],
        items: [
          VendorOrderItem(id: 'i3', name: 'Chicken Tikka', quantity: 1, price: 120),
        ],
        subtotal: 120, taxes: 10, deliveryFee: 20,
      ),
      VendorOrderModel(
        id: '0997', 
        createdAt: DateTime.now().subtract(const Duration(hours: 1)), 
        itemsCount: 10, 
        amount: 1500, 
        status: OpsOrderStatus.ready, 
        orderType: 'Bulk', 
        eta: '0m', 
        dietaryTags: ['Veg', 'Gluten-Free'],
        items: [
          VendorOrderItem(id: 'i4', name: 'Veg Biryani', quantity: 5, price: 200),
          VendorOrderItem(id: 'i5', name: 'Garlic Naan', quantity: 5, price: 100),
        ],
        subtotal: 1500, taxes: 0, deliveryFee: 0,
      ),
      VendorOrderModel(
        id: '0996', 
        createdAt: DateTime.now().subtract(const Duration(minutes: 2)), 
        itemsCount: 50, 
        amount: 7500, 
        status: OpsOrderStatus.placed, 
        orderType: 'Bulk', 
        eta: '-', 
        dietaryTags: ['Veg'],
        items: [
          VendorOrderItem(id: 'i6', name: 'Paneer Butter Masala', quantity: 25, price: 200),
          VendorOrderItem(id: 'i7', name: 'Garlic Naan', quantity: 25, price: 100),
        ],
        subtotal: 7500, taxes: 0, deliveryFee: 0,
      ),
      VendorOrderModel(
        id: '0995', 
        createdAt: DateTime.now().subtract(const Duration(minutes: 8)), 
        itemsCount: 25, 
        amount: 3200, 
        status: OpsOrderStatus.placed, 
        orderType: 'Bulk', 
        eta: '-', 
        dietaryTags: ['Non-Veg'],
        items: [
          VendorOrderItem(id: 'i8', name: 'Chicken Tikka', quantity: 25, price: 120),
        ],
        subtotal: 3000, taxes: 100, deliveryFee: 100,
      ),
      VendorOrderModel(
        id: '0994', 
        createdAt: DateTime.now().subtract(const Duration(minutes: 12)), 
        itemsCount: 100, 
        amount: 12000, 
        status: OpsOrderStatus.placed, 
        orderType: 'Bulk', 
        eta: '-', 
        dietaryTags: ['Veg', 'Jain'],
        items: [
          VendorOrderItem(id: 'i9', name: 'Veg Biryani', quantity: 50, price: 150),
          VendorOrderItem(id: 'i10', name: 'Garlic Naan', quantity: 50, price: 90),
        ],
        subtotal: 12000, taxes: 0, deliveryFee: 0,
      ),
    ];

    state = AsyncValue.data(VendorOrdersState(orders: initialOrders));
    _startMockSocket();
  }

  void _startMockSocket() {
    _socketTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
      if (!state.hasValue) return;
      final currentState = state.value!;
      
      final newOrder = VendorOrderModel(
        id: '${_orderCounter++}',
        createdAt: DateTime.now(),
        itemsCount: 2,
        amount: 300,
        status: OpsOrderStatus.placed,
        orderType: 'Instant',
        eta: '25m',
        dietaryTags: ['Veg'],
      );

      final updatedOrders = [newOrder, ...currentState.orders];
      state = AsyncValue.data(currentState.copyWith(orders: updatedOrders, hasNewOrder: true));
    });
  }

  void clearNewOrderFlag() {
    if (state.hasValue) {
      state = AsyncValue.data(state.value!.copyWith(hasNewOrder: false));
    }
  }

  // ── Linear progression map ──────────────────────────────────
  static const Map<OpsOrderStatus, OpsOrderStatus> _progressionChain = {
    OpsOrderStatus.placed: OpsOrderStatus.accepted,
    OpsOrderStatus.accepted: OpsOrderStatus.preparing,
    OpsOrderStatus.preparing: OpsOrderStatus.ready,
    OpsOrderStatus.ready: OpsOrderStatus.completed,
  };

  /// Returns the next valid forward status, or null if terminal.
  OpsOrderStatus? getNextStatus(OpsOrderStatus current) => _progressionChain[current];

  /// Returns a human-readable label for the next action.
  String getNextActionLabel(OpsOrderStatus current) {
    switch (current) {
      case OpsOrderStatus.placed: return 'Accept';
      case OpsOrderStatus.accepted: return 'Start Preparing';
      case OpsOrderStatus.preparing: return 'Mark Ready';
      case OpsOrderStatus.ready: return 'Complete';
      default: return '';
    }
  }

  /// Validates and performs the transition. Returns null on success, or an error string.
  String? advanceOrder(String id) {
    if (!state.hasValue) return 'State unavailable';
    final currentState = state.value!;
    final idx = currentState.orders.indexWhere((o) => o.id == id);
    if (idx == -1) return 'Order not found';
    final order = currentState.orders[idx];
    final next = getNextStatus(order.status);
    if (next == null) return 'Order is already in a terminal state (${order.status.name}).';

    _lastActionOrderId = id;
    _lastActionPreviousStatus = order.status;
    _undoTimer?.cancel();
    _undoTimer = Timer(const Duration(seconds: 5), () {
      _lastActionOrderId = null;
      _lastActionPreviousStatus = null;
    });

    _updateOrderStatus(id, next);
    return null;
  }

  /// Whether an undo is currently available.
  bool get canUndo => _lastActionOrderId != null && _lastActionPreviousStatus != null;
  String? get undoOrderId => _lastActionOrderId;

  /// Reverts the last action if within the 5-second window.
  void undoLastAction() {
    if (_lastActionOrderId != null && _lastActionPreviousStatus != null) {
      _updateOrderStatus(_lastActionOrderId!, _lastActionPreviousStatus!);
      _undoTimer?.cancel();
      _lastActionOrderId = null;
      _lastActionPreviousStatus = null;
    }
  }

  // ── Direct actions (kept for backward compat) ──────────────
  void acceptOrder(String id) => _updateOrderStatus(id, OpsOrderStatus.accepted);
  void rejectOrder(String id) => _updateOrderStatus(id, OpsOrderStatus.rejected);
  void startPreparing(String id) => _updateOrderStatus(id, OpsOrderStatus.preparing);
  void markReady(String id) => _updateOrderStatus(id, OpsOrderStatus.ready);
  void completeOrder(String id) => _updateOrderStatus(id, OpsOrderStatus.completed);

  void bulkAcceptOrders(List<String> ids, String eta) async {
    if (!state.hasValue) return;
    await Future.delayed(const Duration(milliseconds: 600));
    final currentState = state.value!;
    final updatedOrders = currentState.orders.map((o) {
      if (ids.contains(o.id)) {
        if (o.id == '0995') {
          return o.copyWith(bulkErrorMessage: 'Inventory insufficient for this batch.');
        }
        return o.copyWith(status: OpsOrderStatus.accepted, eta: eta, bulkErrorMessage: null);
      }
      return o;
    }).toList();
    state = AsyncValue.data(currentState.copyWith(orders: updatedOrders));
  }

  void _updateOrderStatus(String id, OpsOrderStatus newStatus) {
    if (!state.hasValue) return;
    final currentState = state.value!;
    final updatedOrders = currentState.orders.map((o) {
      if (o.id == id) return o.copyWith(status: newStatus);
      return o;
    }).toList();
    state = AsyncValue.data(currentState.copyWith(orders: updatedOrders));
  }

  /// Batch update status for all orders containing a specific item.
  /// Used in V-16 Batch Summary.
  Future<Map<String, dynamic>> batchUpdateStatusByItem(String itemName, OpsOrderStatus targetStatus) async {
    if (!state.hasValue) return {'success': false, 'error': 'State unavailable'};
    
    // Simulate API delay
    await Future.delayed(const Duration(milliseconds: 800));
    
    final currentState = state.value!;
    int updatedCount = 0;
    List<String> failedIds = [];
    
    final updatedOrders = currentState.orders.map((o) {
      final hasItem = o.items.any((item) => item.name == itemName);
      if (hasItem && _isValidTransition(o.status, targetStatus)) {
        // Simulate random failure for demo (e.g. order 0995 always fails)
        if (o.id == '0995') {
          failedIds.add(o.id);
          return o;
        }
        updatedCount++;
        return o.copyWith(status: targetStatus);
      }
      return o;
    }).toList();
    
    state = AsyncValue.data(currentState.copyWith(orders: updatedOrders));
    
    return {
      'success': true,
      'updatedCount': updatedCount,
      'failedIds': failedIds,
    };
  }

  // --- Capacity & Limits (V-18, V-19) ---

  Future<void> toggleAcceptingOrders(bool value) async {
    if (!state.hasValue) return;
    // Simulated API call EP-122
    await Future.delayed(const Duration(milliseconds: 500));
    state = AsyncValue.data(state.value!.copyWith(isAcceptingOrders: value));
  }

  Future<void> updateOrderLimits({
    required int maxPerHour,
    required int maxParallel,
  }) async {
    if (!state.hasValue) return;
    // Simulated API call EP-121
    await Future.delayed(const Duration(seconds: 1));
    state = AsyncValue.data(state.value!.copyWith(
      maxOrdersPerHour: maxPerHour,
      maxParallelPreparing: maxParallel,
    ));
  }

  Future<void> refreshCapacity() async {
    if (!state.hasValue) return;
    // Simulated API call EP-137
    await Future.delayed(const Duration(milliseconds: 300));
    // Randomly fluctuate for demo
    final currentState = state.value!;
    final random = (currentState.currentCapacity + (DateTime.now().second % 3) - 1).clamp(0, currentState.maxCapacity);
    state = AsyncValue.data(currentState.copyWith(currentCapacity: random));
  }

  bool _isValidTransition(OpsOrderStatus current, OpsOrderStatus target) {
    // Basic logic: can't move backward or stay same, and can't move from terminal states
    if (current == target) return false;
    if (current == OpsOrderStatus.completed || current == OpsOrderStatus.rejected || current == OpsOrderStatus.cancelled) return false;
    
    // In a real app, we'd check if target is logically after current
    // For simplicity, we just check if target comes after current in the enum
    return target.index > current.index;
  }

  @override
  void dispose() {
    _socketTimer?.cancel();
    _undoTimer?.cancel();
    super.dispose();
  }
}
