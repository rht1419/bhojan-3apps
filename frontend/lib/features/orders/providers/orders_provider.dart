import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../discovery/services/discovery_service.dart';
import '../models/order_model.dart';
import '../services/order_service.dart';

final ordersProvider =
    StateNotifierProvider<OrdersNotifier, AsyncValue<List<OrderSummary>>>(
  (ref) => OrdersNotifier(ref),
);

class OrdersNotifier extends StateNotifier<AsyncValue<List<OrderSummary>>> {
  final Ref _ref;

  OrdersNotifier(this._ref) : super(const AsyncValue.loading()) {
    _loadOrders();
  }

  Future<void> _loadOrders({String? status}) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final orders = await _ref.read(orderServiceProvider).listOrders(status: status);
      // Backend may omit has_rating in some list payloads; reconcile with my ratings.
      try {
        final myRatings = await _ref.read(discoveryServiceProvider).getMyRatings();
        final ratedOrderIds = myRatings.map((r) => r.orderId).toSet();
        return orders
            .map(
              (o) => ratedOrderIds.contains(o.orderId)
                  ? OrderSummary(
                      orderId: o.orderId,
                      orderNumber: o.orderNumber,
                      vendorName: o.vendorName,
                      vendorLogoUrl: o.vendorLogoUrl,
                      placedAt: o.placedAt,
                      itemCount: o.itemCount,
                      primaryItemName: o.primaryItemName,
                      totalAmount: o.totalAmount,
                      status: o.status,
                      category: o.category,
                      deliveryType: o.deliveryType,
                      deliveryAddress: o.deliveryAddress,
                      hasRating: true,
                      type: o.type,
                      vendorProfileId: o.vendorProfileId,
                      tenantId: o.tenantId,
                      itemsPreviewLine: o.itemsPreviewLine,
                    )
                  : o,
            )
            .toList();
      } catch (_) {
        return orders;
      }
    });
  }

  Future<void> refresh() => _loadOrders();

  Future<void> filterByStatus(String? status) => _loadOrders(status: status);

  Future<void> cancelOrder(String orderId, {String? reason}) async {
    try {
      await _ref.read(orderServiceProvider).cancelOrder(orderId, reason: reason);
      // Update local state optimistically
      if (state.hasValue) {
        final updated = state.value!.map((o) {
          if (o.orderId == orderId) {
            return OrderSummary(
              orderId: o.orderId,
              orderNumber: o.orderNumber,
              vendorName: o.vendorName,
              vendorLogoUrl: o.vendorLogoUrl,
              placedAt: o.placedAt,
              itemCount: o.itemCount,
              primaryItemName: o.primaryItemName,
              totalAmount: o.totalAmount,
              status: OrderStatus.cancelled,
              category: OrderCategory.past,
              deliveryType: o.deliveryType,
              deliveryAddress: o.deliveryAddress,
              hasRating: o.hasRating,
              type: o.type,
              vendorProfileId: o.vendorProfileId,
              tenantId: o.tenantId,
              itemsPreviewLine: o.itemsPreviewLine,
            );
          }
          return o;
        }).toList();
        state = AsyncValue.data(updated);
      }
    } catch (e) {
      // Refresh from server on failure
      await _loadOrders();
    }
  }

  Future<void> rateOrder(
    String orderId, {
    required int rating,
    String? review,
  }) async {
    await _ref
        .read(orderServiceProvider)
        .rateOrder(orderId, rating: rating, review: review);
    // Mark as rated locally
    if (state.hasValue) {
      final updated = state.value!.map((o) {
        if (o.orderId == orderId) {
          return OrderSummary(
            orderId: o.orderId,
            orderNumber: o.orderNumber,
            vendorName: o.vendorName,
            vendorLogoUrl: o.vendorLogoUrl,
            placedAt: o.placedAt,
            itemCount: o.itemCount,
            primaryItemName: o.primaryItemName,
            totalAmount: o.totalAmount,
            status: o.status,
            category: o.category,
            deliveryType: o.deliveryType,
            deliveryAddress: o.deliveryAddress,
            hasRating: true,
            type: o.type,
            vendorProfileId: o.vendorProfileId,
            tenantId: o.tenantId,
            itemsPreviewLine: o.itemsPreviewLine,
          );
        }
        return o;
      }).toList();
      state = AsyncValue.data(updated);
    }
  }
}
