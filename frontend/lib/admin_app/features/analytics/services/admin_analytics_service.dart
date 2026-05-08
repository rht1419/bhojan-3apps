import 'package:bhojan_frontend/core/api/api_client.dart';
import 'package:bhojan_frontend/core/api/api_endpoints.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/features/auth/providers/auth_provider.dart';

class AdminAnalyticsService {
  final ApiClient _apiClient;

  AdminAnalyticsService(this._apiClient);

  Future<Map<String, dynamic>> getRecurringSummary({String? from, String? to}) async {
    final Map<String, dynamic> query = {};
    if (from != null) query['from'] = from;
    if (to != null) query['to'] = to;

    final response = await _apiClient.get(
      ApiEndpoints.adminRecurringAnalytics,
      queryParameters: query,
    );

    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] == true) {
      return resData['data'] as Map<String, dynamic>;
    }
    throw Exception(resData['message'] ?? 'Failed to load recurring analytics');
  }
}

final adminAnalyticsServiceProvider = Provider<AdminAnalyticsService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AdminAnalyticsService(apiClient);
});
