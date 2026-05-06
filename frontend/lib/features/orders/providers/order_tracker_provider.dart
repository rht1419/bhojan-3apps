import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/order_tracker_model.dart';

final orderTrackerProvider = AsyncNotifierProviderFamily<OrderTrackerNotifier, OrderTrackerState, String>(() {
  return OrderTrackerNotifier();
});

class OrderTrackerNotifier extends FamilyAsyncNotifier<OrderTrackerState, String> {
  Timer? _mockSocketTimer;
  late String _orderId;

  @override
  FutureOr<OrderTrackerState> build(String arg) async {
    _orderId = arg;
    
    // Initial state
    final initialState = OrderTrackerState(
      orderId: _orderId,
      currentStatus: OrderStatus.placed,
      vendorName: 'The Green Bowl', // Mock vendor
      items: [
        OrderItem(id: '1', name: 'Cold Pressed Green Juice', quantity: 2, unitPrice: 11.0),
        OrderItem(id: '2', name: 'Avocado Chicken Salad', quantity: 1, unitPrice: 14.50, instructions: 'No onions, extra dressing'),
      ],
      estimatedReadyTime: DateTime.now().add(const Duration(minutes: 30)),
      timeline: {
        OrderStatus.placed: DateTime.now(),
      },
    );

    // Simulate socket connection to progress order statuses every 8 seconds
    _startMockSocket();

    return initialState;
  }

  void _startMockSocket() {
    _mockSocketTimer?.cancel();
    _mockSocketTimer = Timer.periodic(const Duration(seconds: 8), (timer) {
      if (!state.hasValue) return;
      final current = state.value!;
      
      OrderStatus nextStatus;
      switch (current.currentStatus) {
        case OrderStatus.placed:
          nextStatus = OrderStatus.accepted;
          break;
        case OrderStatus.accepted:
          nextStatus = OrderStatus.preparing;
          break;
        case OrderStatus.preparing:
          nextStatus = OrderStatus.ready;
          break;
        case OrderStatus.ready:
          nextStatus = OrderStatus.completed;
          timer.cancel(); // Stop tracking when completed
          break;
        default:
          timer.cancel();
          return;
      }

      final updatedTimeline = Map<OrderStatus, DateTime>.from(current.timeline);
      updatedTimeline[nextStatus] = DateTime.now();

      state = AsyncData(current.copyWith(
        currentStatus: nextStatus,
        timeline: updatedTimeline,
      ));
    });
  }

  Future<void> updateQuantity(String itemId, int newQuantity) async {
    if (!state.hasValue) return;
    final current = state.value!;
    
    // Only allow edit in early stages
    if (current.currentStatus != OrderStatus.placed && current.currentStatus != OrderStatus.accepted) {
      return;
    }

    final newItems = current.items.map((item) {
      if (item.id == itemId) {
        return item.copyWith(quantity: newQuantity);
      }
      return item;
    }).where((item) => item.quantity > 0).toList();

    state = AsyncData(current.copyWith(items: newItems));
  }

  // A method for support or cancelling (for future integration)
  Future<void> cancelOrder() async {
    if (!state.hasValue) return;
    final current = state.value!;
    
    if (current.currentStatus == OrderStatus.placed || current.currentStatus == OrderStatus.accepted) {
      _mockSocketTimer?.cancel();
      final updatedTimeline = Map<OrderStatus, DateTime>.from(current.timeline);
      updatedTimeline[OrderStatus.cancelled] = DateTime.now();
      
      state = AsyncData(current.copyWith(
        currentStatus: OrderStatus.cancelled,
        timeline: updatedTimeline,
      ));
    }
  }

  @override
  void kDispose() {
    _mockSocketTimer?.cancel();
  }
}
