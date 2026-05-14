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

  Future<void> _loadOrders({String? status, bool silent = false}) async {
    final previous = state;
    if (!silent || !previous.hasValue) {
      state = const AsyncValue.loading();
    }
    try {
      final orders =
          await _ref.read(orderServiceProvider).listOrders(status: status);
      final merged = silent && previous.hasValue
          ? _reuseRatingsFromPrevious(orders, previous.value!)
          : await _mergeRatingsFromDiscovery(orders);
      state = AsyncValue.data(merged);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<List<OrderSummary>> _mergeRatingsFromDiscovery(
      List<OrderSummary> orders) async {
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
                    rejectionReason: o.rejectionReason,
                  )
                : o,
          )
          .toList();
    } catch (_) {
      return orders;
    }
  }

  List<OrderSummary> _reuseRatingsFromPrevious(
    List<OrderSummary> orders,
    List<OrderSummary> previous,
  ) {
    final ratedIds =
        previous.where((o) => o.hasRating).map((o) => o.orderId).toSet();
    return orders.map((o) {
      if (!ratedIds.contains(o.orderId)) return o;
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
        rejectionReason: o.rejectionReason,
      );
    }).toList();
  }

  Future<void> refresh({bool silent = false}) =>
      _loadOrders(silent: silent);

  Future<void> filterByStatus(String? status) =>
      _loadOrders(status: status, silent: false);

  void applyRealtimeUpdate({
    required String orderId,
    required OrderStatus status,
    String? rejectionReason,
  }) {
    if (!state.hasValue) return;
    final current = state.value!;
    final updated = current.map((o) {
      if (o.orderId != orderId) return o;
      return _copyOrder(
        o,
        status: status,
        category: _categoryForStatus(status),
        rejectionReason: rejectionReason ?? o.rejectionReason,
      );
    }).toList();
    state = AsyncValue.data(updated);
  }

  OrderCategory _categoryForStatus(OrderStatus status) {
    switch (status) {
      case OrderStatus.placed:
      case OrderStatus.accepted:
      case OrderStatus.preparing:
      case OrderStatus.ready:
        return OrderCategory.active;
      case OrderStatus.completed:
      case OrderStatus.cancelled:
      case OrderStatus.rejected:
        return OrderCategory.past;
    }
  }

  OrderSummary _copyOrder(
    OrderSummary o, {
    required OrderStatus status,
    required OrderCategory category,
    bool? hasRating,
    String? rejectionReason,
  }) {
    return OrderSummary(
      orderId: o.orderId,
      orderNumber: o.orderNumber,
      vendorName: o.vendorName,
      vendorLogoUrl: o.vendorLogoUrl,
      placedAt: o.placedAt,
      itemCount: o.itemCount,
      primaryItemName: o.primaryItemName,
      totalAmount: o.totalAmount,
      status: status,
      category: category,
      deliveryType: o.deliveryType,
      deliveryAddress: o.deliveryAddress,
      hasRating: hasRating ?? o.hasRating,
      type: o.type,
      vendorProfileId: o.vendorProfileId,
      tenantId: o.tenantId,
      itemsPreviewLine: o.itemsPreviewLine,
      rejectionReason: rejectionReason,
    );
  }

  Future<void> cancelOrder(String orderId, {String? reason}) async {
    try {
      await _ref.read(orderServiceProvider).cancelOrder(orderId, reason: reason);
      // Update local state optimistically
      if (state.hasValue) {
        final updated = state.value!.map((o) {
          if (o.orderId == orderId) {
            return _copyOrder(
              o,
              status: OrderStatus.cancelled,
              category: OrderCategory.past,
              rejectionReason: o.rejectionReason,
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
          return _copyOrder(
            o,
            status: o.status,
            category: o.category,
            hasRating: true,
            rejectionReason: o.rejectionReason,
          );
        }
        return o;
      }).toList();
      state = AsyncValue.data(updated);
    }
  }
}
