import 'package:user_app/core/api/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/utils/api_datetime.dart';
import '../../../core/api/api_endpoints.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/order_model.dart';
import '../models/order_tracker_model.dart';

/// Result of [OrderService.placeOrder] — includes human-readable [orderNumber] for UI.
class PlaceOrderResult {
  final String orderId;
  final String? orderNumber;

  const PlaceOrderResult({required this.orderId, this.orderNumber});
}

class OrderService {
  final ApiClient _client;

  OrderService(this._client);

  num? _asNum(dynamic value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value);
    return null;
  }

  /// EP-108 POST /orders — place a new order from cart.
  Future<PlaceOrderResult> placeOrder({
    required String cartSessionId,
    String orderType = 'INSTANT',
    String paymentMethod = 'CASH',
    required String deliveryType, // DINE_IN | TAKEAWAY | DESK_DELIVERY
    String? deliveryAddress,
    String? scheduledFor,
    String? notes,
  }) async {
    final payload = {
      'cart_session_id': cartSessionId,
      'order_type': orderType,
      'payment_method': paymentMethod,
      'delivery_type': deliveryType,
      if (deliveryAddress != null) 'delivery_address': deliveryAddress,
      if (scheduledFor != null) 'scheduled_for': scheduledFor,
      if (notes != null) 'notes': {'instructions': notes},
    };
    
    print('DEBUG: Order payload being sent: $payload');
    
    final res = await _client.post(ApiEndpoints.placeOrder, data: payload);
    final body = res.data as Map<String, dynamic>;
    final data = body['data'];
    final map = data is Map<String, dynamic> ? data : <String, dynamic>{};
    final id = (map['id'] ?? map['order_id'] ?? map['orderId']) as String?;
    if (id == null || id.isEmpty) {
      throw StateError('placeOrder: missing order id in response');
    }
    final rawNum = map['order_number'] as String? ?? map['orderNumber'] as String?;
    final orderNumber =
        rawNum != null && rawNum.trim().isNotEmpty ? rawNum.trim() : null;
    return PlaceOrderResult(orderId: id, orderNumber: orderNumber);
  }

  /// EP-109 GET /orders — list orders for the authenticated user.
  Future<List<OrderSummary>> listOrders({
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    final res = await _client.get(ApiEndpoints.ordersList, queryParameters: {
      if (status != null) 'status': status,
      'page': page,
      'limit': limit,
    });
    final body = res.data as Map<String, dynamic>;
    final payload = body['data'];
    final list = payload is List
        ? payload
        : (payload is Map<String, dynamic>
                ? (payload['data'] as List?)
                : null) ??
            [];
    return list
        .cast<Map<String, dynamic>>()
        .map(OrderSummary.fromJson)
        .toList();
  }

  /// EP-110 GET /orders/:id — full order detail.
  Future<OrderDetail> getOrder(String orderId) async {
    final res = await _client.get(ApiEndpoints.orderById(orderId));
    final body = res.data as Map<String, dynamic>;
    return OrderDetail.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// EP-113 GET /orders/:id/track — lightweight tracking snapshot.
  Future<OrderTrackerState> trackOrder(String orderId) async {
    final res = await _client.get(
      ApiEndpoints.orderTrack(orderId),
      queryParameters: {'_t': DateTime.now().millisecondsSinceEpoch},
    );
    final body = res.data as Map<String, dynamic>;
    final data = body['data'] as Map<String, dynamic>;
    return _mapTrackResponse(orderId, data);
  }

  /// EP-112 PATCH /orders/:id/cancel
  Future<void> cancelOrder(String orderId, {String? reason}) async {
    await _client.dio.patch(
      ApiEndpoints.orderCancel(orderId),
      data: {if (reason != null) 'reason': reason},
    );
  }

  /// EP-111 PATCH /orders/:id/edit
  Future<void> editOrder(String orderId, Map<String, dynamic> changes) async {
    await _client.dio.patch(ApiEndpoints.orderEdit(orderId), data: changes);
  }

  /// EP-114 POST /orders/:id/rate
  Future<void> rateOrder(
    String orderId, {
    required int rating,
    String? review,
    String? imageUrl,
  }) async {
    await _client.post(ApiEndpoints.orderRate(orderId), data: {
      'rating': rating,
      if (review != null && review.isNotEmpty) 'review': review,
    });
  }

  OrderTrackerState _mapTrackResponse(
    String orderId,
    Map<String, dynamic> data,
  ) {
    final rawStatus = data['status'] as String? ?? 'placed';
    final currentStatus = _statusFromString(rawStatus);

    final rawItems =
        (data['items'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final items = rawItems.map(OrderItem.fromJson).toList();

    final history =
        (data['status_history'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final timeline = <OrderStatus, DateTime>{};
    for (final entry in history) {
      final s = _statusFromString(
        (entry['status'] ?? entry['to_status']) as String?,
      );
      final t = entry['changed_at'] as String?;
      if (t != null) {
        final parsed = parseApiDateTimeToLocal(t);
        final prev = timeline[s];
        if (prev == null || parsed.isAfter(prev)) timeline[s] = parsed;
      }
    }

    String? rejectionReason = rejectReasonFromJsonMap(data);
    if (rejectionReason == null || rejectionReason.isEmpty) {
      for (final entry in history) {
        final toStatus = (entry['to_status'] ?? entry['status']) as String?;
        if (toStatus?.toUpperCase() == 'REJECTED') {
          final meta = entry['metadata'];
          if (meta is Map) {
            rejectionReason =
                meta['notes'] as String? ?? meta['reason'] as String?;
          }
          break;
        }
      }
    }

    final etaMinsRaw = _asNum(data['eta_mins'] ?? data['eta_minutes'])?.toInt();

    DateTime? parsedReady;
    final era = data['estimated_ready_at'];
    if (era is String && era.isNotEmpty) {
      parsedReady = parseApiDateTimeToLocal(era);
    }
    final readyAtRaw = data['ready_at'];
    if (parsedReady == null && readyAtRaw is String && readyAtRaw.isNotEmpty) {
      parsedReady = parseApiDateTimeToLocal(readyAtRaw);
    }

    final estimatedReady = parsedReady ??
        DateTime.now().add(Duration(minutes: etaMinsRaw ?? 30));

    /// Remaining minutes until ready — derived from vendor `estimated_ready_at`
    /// when present so updates (accept / PATCH eta) stay accurate over time.
    int? etaMins = etaMinsRaw;
    if (parsedReady != null) {
      final diff = parsedReady.difference(DateTime.now());
      etaMins = diff.inMinutes < 0 ? 0 : diff.inMinutes;
    }

    final placedAt = data['placed_at'] != null
        ? parseApiDateTimeToLocal(data['placed_at'] as String)
        : null;

    return OrderTrackerState(
      orderId: orderId,
      orderNumber: data['order_number'] as String? ?? '',
      currentStatus: currentStatus,
      vendorName: (data['vendor']?['business_name'] ??
          data['vendor_name'] ??
          '') as String,
      items: items,
      estimatedReadyTime: estimatedReady,
      timeline: timeline,
      etaMins: etaMins,
      deliveryType: deliveryTypeFromString(data['delivery_type'] as String?),
      deliveryAddress: data['delivery_address'] as String?,
      totalAmount: _asNum(data['total_amount'])?.toDouble() ?? 0.0,
      rejectionReason: rejectionReason,
      placedAt: placedAt,
    );
  }

  OrderStatus _statusFromString(String? raw) {
    switch (raw?.toLowerCase()) {
      case 'placed':
        return OrderStatus.placed;
      case 'accepted':
        return OrderStatus.accepted;
      case 'preparing':
        return OrderStatus.preparing;
      case 'ready':
        return OrderStatus.ready;
      case 'completed':
      case 'delivered':
      case 'collected':
      case 'picked_up':
        return OrderStatus.completed;
      case 'cancelled':
        return OrderStatus.cancelled;
      case 'rejected':
        return OrderStatus.rejected;
      default:
        return OrderStatus.placed;
    }
  }
}

final orderServiceProvider = Provider<OrderService>((ref) {
  return OrderService(ref.read(apiClientProvider));
});

