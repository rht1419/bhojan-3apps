import 'package:user_app/core/api/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/recurring_order_model.dart';

class RecurringOrderService {
  final ApiClient _client;

  RecurringOrderService(this._client);

  /// EP-116 GET /recurring-orders
  Future<List<RecurringOrder>> list({bool? isActive, int page = 1}) async {
    final res = await _client.get(
      ApiEndpoints.recurringOrdersList,
      queryParameters: {
        if (isActive != null) 'is_active': isActive,
        'page': page,
      },
    );
    final body = res.data as Map<String, dynamic>;
    final payload = body['data'];
    final list = payload is List
        ? payload
        : (payload is Map<String, dynamic> ? (payload['data'] as List?) : null) ?? [];
    return list
        .cast<Map<String, dynamic>>()
        .map(RecurringOrder.fromJson)
        .toList();
  }

  /// EP-117 GET /recurring-orders/:id
  Future<RecurringOrder> getById(String id) async {
    final res = await _client.get(ApiEndpoints.recurringOrderById(id));
    final body = res.data as Map<String, dynamic>;
    return RecurringOrder.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// EP-116 POST /recurring-orders
  Future<RecurringOrder> create(Map<String, dynamic> data) async {
    final res = await _client.post(ApiEndpoints.recurringOrderCreate, data: data);
    final body = res.data as Map<String, dynamic>;
    final raw = body['data'];
    if (raw is Map<String, dynamic>) {
      return RecurringOrder.fromJson(Map<String, dynamic>.from(raw));
    }
    final createdId = raw is String ? raw : body['recurring_order_id'];
    return RecurringOrder.fromJson(<String, dynamic>{
      'id': createdId,
      'recurring_order_id': createdId,
      'next_order_at': body['next_order_at'],
      'is_active': body['is_active'] ?? true,
      'days': data['days'],
      'frequency_display': (data['frequency'] as String?) ?? 'Daily',
    });
  }

  /// EP-118 PATCH /recurring-orders/:id
  Future<RecurringOrder> update(String id, Map<String, dynamic> data) async {
    final res = await _client.dio.patch(
      ApiEndpoints.recurringOrderUpdate(id),
      data: data,
    );
    final body = res.data as Map<String, dynamic>;
    return RecurringOrder.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// EP-121 PATCH /recurring-orders/:id/pause
  Future<void> pause(String id, {String? reason}) async {
    await _client.dio.patch(
      ApiEndpoints.recurringOrderPause(id),
      data: {if (reason != null) 'reason': reason},
    );
  }

  /// EP-122 PATCH /recurring-orders/:id/resume
  Future<void> resume(String id) async {
    await _client.dio.patch(ApiEndpoints.recurringOrderResume(id));
  }

  /// EP-119 DELETE /recurring-orders/:id
  Future<void> cancel(String id) async {
    await _client.delete(ApiEndpoints.recurringOrderCancel(id));
  }
}

final recurringOrderServiceProvider = Provider<RecurringOrderService>((ref) {
  return RecurringOrderService(ref.read(apiClientProvider));
});

