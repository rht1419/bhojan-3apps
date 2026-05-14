import 'package:dio/dio.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';

/// EP-138 / EP-139 / EP-140 — vendor-facing recurring subscriptions API.
class VendorSubscriptionsApiService {
  VendorSubscriptionsApiService(this._client);

  final ApiClient _client;

  Exception _parseError(DioException e) {
    final data = e.response?.data;
    var message = e.message ?? 'Request failed';
    if (data is Map<String, dynamic>) {
      final err = data['error'];
      if (err is Map && err['message'] != null) {
        message = err['message'].toString();
      } else if (data['message'] != null) {
        message = data['message'].toString();
      }
    }
    return Exception(message);
  }

  Future<List<Map<String, dynamic>>> listSubscriptions() async {
    try {
      final res = await _client.get(ApiEndpoints.vendorSubscriptions);
      final body = res.data as Map<String, dynamic>;
      final payload = body['data'];
      final list = payload is List ? payload : <dynamic>[];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }

  Future<void> pauseSubscription(String id, {String? reason}) async {
    try {
      await _client.patch(
        ApiEndpoints.vendorSubscriptionPause(id),
        data: {if (reason != null && reason.isNotEmpty) 'reason': reason},
      );
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }

  Future<void> resumeSubscription(String id) async {
    try {
      await _client.patch(ApiEndpoints.vendorSubscriptionResume(id));
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }
}

