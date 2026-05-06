import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/order_model.dart';
import '../models/order_tracker_model.dart';

final ordersProvider = StateNotifierProvider<OrdersNotifier, AsyncValue<List<OrderSummary>>>((ref) {
  return OrdersNotifier();
});

class OrdersNotifier extends StateNotifier<AsyncValue<List<OrderSummary>>> {
  OrdersNotifier() : super(const AsyncValue.loading()) {
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    state = const AsyncValue.loading();
    // Simulate API delay
    await Future.delayed(const Duration(milliseconds: 800));
    
    final mockOrders = [
      OrderSummary(
        orderId: 'BHO-847291',
        vendorName: 'The Green Bowl Co.',
        vendorLogoUrl: '',
        orderTime: DateTime.now(),
        itemCount: 3,
        totalAmount: 42.50,
        status: OrderStatus.preparing,
        category: OrderCategory.active,
        progress: 0.6,
      ),
      OrderSummary(
        orderId: 'BHO-847102',
        vendorName: 'Artisan Pasta Bar',
        vendorLogoUrl: '',
        orderTime: DateTime.now().subtract(const Duration(days: 1)),
        itemCount: 2,
        totalAmount: 34.00,
        status: OrderStatus.completed,
        category: OrderCategory.past,
      ),
    ];
    
    state = AsyncValue.data(mockOrders);
  }

  Future<void> refresh() => _loadOrders();
}
