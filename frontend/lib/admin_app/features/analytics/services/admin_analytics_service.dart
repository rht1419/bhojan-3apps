import 'package:flutter/foundation.dart';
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

  Future<Map<String, dynamic>> getNotificationAnalytics({
    String? tenantId,
    String? from,
    String? to,
  }) async {
    final Map<String, dynamic> query = {};
    if (tenantId != null) query['tenantId'] = tenantId;
    if (from != null) query['from'] = from;
    if (to != null) query['to'] = to;

    final response = await _apiClient.get(
      ApiEndpoints.adminNotifAnalytics,
      queryParameters: query,
    );

    // Backend returns { kpis, trend, templates, availableTenants } directly in data if successful
    // Or wrapped in success: true, data: { ... }
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] == true) {
      return resData['data'] as Map<String, dynamic>;
    }
    return resData;
  }

  Future<void> exportNotificationAnalytics({
    String? tenantId,
    String? from,
    String? to,
  }) async {
    final Map<String, dynamic> query = {};
    if (tenantId != null) query['tenantId'] = tenantId;
    if (from != null) query['from'] = from;
    if (to != null) query['to'] = to;

    // This usually triggers a browser download or we handle the blob
    // For simplicity in mobile, we can use url_launcher to open the download link
    // or download it via dio and save to file.
    // For now, let's use the ApiClient to get the URL
    final baseUrl = _apiClient.dio.options.baseUrl;
    final queryStr = query.entries.map((e) => '${e.key}=${e.value}').join('&');
    final url = '$baseUrl${ApiEndpoints.adminNotifAnalyticsExport}?$queryStr';
    
    // In a real app, you'd handle authentication headers if needed, 
    // but often for exports we use a one-time token or session cookie.
    debugPrint('Exporting notifications CSV from: $url');
    // For now we'll just log it, but in a real device we'd use url_launcher
  }
}

final adminAnalyticsServiceProvider = Provider<AdminAnalyticsService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AdminAnalyticsService(apiClient);
});
