import 'package:vendor_app/core/api/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../features/auth/providers/vendor_auth_provider.dart';
import '../models/vendor_order_model.dart';

class VendorOrderService {
  final ApiClient _client;

  VendorOrderService(this._client);

  /// EP-123 GET /vendor/orders
  Future<List<VendorOrderModel>> listOrders({
    String? status,
    String? type,
    int page = 1,
  }) async {
    final res = await _client.get(ApiEndpoints.vendorOrders, queryParameters: {
      if (status != null) 'status': status,
      if (type != null) 'type': type,
      'page': page,
    });
    final body = res.data as Map<String, dynamic>;
    final payload = body['data'];
    final list = payload is List
        ? payload
        : (payload is Map<String, dynamic> ? (payload['data'] as List?) : null) ?? [];
    return list
        .cast<Map<String, dynamic>>()
        .map(VendorOrderModel.fromJson)
        .toList();
  }

  /// EP-124 GET /vendor/orders/:id
  Future<VendorOrderModel> getOrder(String orderId) async {
    final res = await _client.get(ApiEndpoints.vendorOrderById(orderId));
    final body = res.data as Map<String, dynamic>;
    return VendorOrderModel.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// EP-125 PATCH /vendor/orders/:id/status
  Future<void> updateStatus(
    String orderId, {
    required String status,
    int? etaMins,
    String? reason,
  }) async {
    await _client.dio.patch(
      ApiEndpoints.vendorOrderStatus(orderId),
      data: {
        'status': status,
        if (etaMins != null) 'eta_mins': etaMins,
        if (reason != null) 'reason': reason,
      },
    );
  }

  /// EP-127 PATCH /vendor/orders/:id/eta
  Future<void> updateEta(String orderId, int etaMins) async {
    await _client.dio.patch(
      ApiEndpoints.vendorOrderEta(orderId),
      data: {'eta_mins': etaMins},
    );
  }

  /// PATCH /vendor/orders/:id/rush
  Future<void> setRushFlag(String orderId) async {
    await _client.dio.patch(ApiEndpoints.vendorOrderRush(orderId));
  }

  /// EP-129 PUT /vendor/orders/bulk-accept
  Future<Map<String, dynamic>> bulkAccept(
    List<String> orderIds,
    int etaMins,
  ) async {
    final res = await _client.put(ApiEndpoints.vendorBulkAccept, data: {
      'order_ids': orderIds,
      'eta_mins': etaMins,
    });
    return res.data as Map<String, dynamic>;
  }

  /// EP-130 GET /vendor/orders/batch-summary
  Future<Map<String, dynamic>> getBatchSummary() async {
    final res = await _client.get(ApiEndpoints.vendorBatchSummary);
    return (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
  }

  /// EP-131 PUT /vendor/orders/batch-status
  Future<Map<String, dynamic>> updateBatchStatus({
    required String itemId,
    required List<String> orderIds,
    required String status,
  }) async {
    final res = await _client.put(ApiEndpoints.vendorBatchStatus, data: {
      'item_id': itemId,
      'order_ids': orderIds,
      'status': status,
    });
    return res.data as Map<String, dynamic>;
  }

  /// EP-137 GET /vendor/orders/capacity-check
  ///
  /// Normalises backend keys (`current_active_orders`, `concurrent_max`,
  /// `accepts_orders`) into the shape the orders provider expects
  /// (`current_active`, `max_capacity`, `is_accepting_orders`).
  Future<Map<String, dynamic>> getCapacity() async {
    final res = await _client.get(ApiEndpoints.vendorCapacityCheck);
    final raw = (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;

    int? _asInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    bool? _asBool(dynamic v) {
      if (v is bool) return v;
      if (v is String) {
        if (v.toLowerCase() == 'true') return true;
        if (v.toLowerCase() == 'false') return false;
      }
      return null;
    }

    return {
      'current_active':
          _asInt(raw['current_active']) ?? _asInt(raw['current_active_orders']) ?? 0,
      'max_capacity':
          _asInt(raw['max_capacity']) ?? _asInt(raw['concurrent_max']) ?? 20,
      'is_accepting_orders':
          _asBool(raw['is_accepting_orders']) ?? _asBool(raw['accepts_orders']) ?? true,
      'utilization_pct': _asInt(raw['utilization_pct']) ?? 0,
    };
  }

  /// EP-135 PATCH /vendor/settings/capacity — toggle accepting orders
  Future<void> toggleAcceptingOrders(bool accepting, {String? pauseUntil}) async {
    await _client.dio.patch(ApiEndpoints.vendorSettingsCapacity, data: {
      'is_accepting_orders': accepting,
      if (pauseUntil != null) 'pause_until': pauseUntil,
    });
  }

  /// EP-134 PATCH /vendor/settings/order-limits
  Future<void> updateOrderLimits({
    required int maxPerHour,
    required int maxParallel,
  }) async {
    await _client.dio.patch(ApiEndpoints.vendorSettingsOrderLimits, data: {
      'max_orders_per_hour': maxPerHour,
      'max_parallel_preparing': maxParallel,
    });
  }

  /// EP-132 GET /vendor/orders/stats
  Future<Map<String, dynamic>> getStats({String? date}) async {
    final res = await _client.get(ApiEndpoints.vendorOrderStats,
        queryParameters: {if (date != null) 'date': date});
    return (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
  }

  Future<void> editOrder(
    String orderId, {
    List<Map<String, dynamic>>? updateItems,
    List<String>? removeItemIds,
    required String reason,
  }) async {
    await _client.dio.patch(
      ApiEndpoints.vendorOrderEdit(orderId),
      data: {
        if (updateItems != null && updateItems.isNotEmpty) 'update_items': updateItems,
        if (removeItemIds != null && removeItemIds.isNotEmpty) 'remove_item_ids': removeItemIds,
        'reason': reason,
      },
    );
  }
}

final vendorOrderServiceProvider = Provider<VendorOrderService>((ref) {
  return VendorOrderService(ref.read(apiClientProvider));
});



