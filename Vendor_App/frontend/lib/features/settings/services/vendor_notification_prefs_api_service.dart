import 'package:dio/dio.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_endpoints.dart';

/// EP-149 / EP-150 / vendor notification test (NOTIF-V01).
class VendorNotificationPrefsApiService {
  VendorNotificationPrefsApiService(this._client);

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

  static Map<String, dynamic> _asStringKeyMap(dynamic data) {
    if (data == null) return {};
    if (data is Map<String, dynamic>) return Map<String, dynamic>.from(data);
    if (data is Map) {
      return Map<String, dynamic>.fromEntries(
        data.entries.map((e) => MapEntry(e.key.toString(), e.value)),
      );
    }
    return {};
  }

  Future<Map<String, dynamic>> getNotificationPrefs() async {
    try {
      final res = await _client.get(ApiEndpoints.vendorSettingsNotifications);
      final body = res.data;
      if (body is! Map) return {};
      final mapBody = _asStringKeyMap(body);
      final fromData = _asStringKeyMap(mapBody['data']);
      if (fromData.isNotEmpty) return fromData;
      return mapBody;
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }

  Future<Map<String, dynamic>> updateNotificationPrefs(
      Map<String, dynamic> patch,) async {
    try {
      final res =
          await _client.patch(ApiEndpoints.vendorSettingsNotifications, data: patch);
      final body = res.data;
      if (body is! Map) return {};
      final mapBody = _asStringKeyMap(body);
      final fromData = _asStringKeyMap(mapBody['data']);
      if (fromData.isNotEmpty) return fromData;
      return mapBody;
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }

  /// Returns `{ sent: bool, reason?: string, tokens_count?: int }` (wrapped in `data` by API).
  Future<Map<String, dynamic>> sendTestPush() async {
    try {
      final res = await _client.post(ApiEndpoints.vendorNotificationsTest);
      final body = res.data as Map<String, dynamic>;
      final data = body['data'];
      if (data is Map<String, dynamic>) return Map<String, dynamic>.from(data);
      return Map<String, dynamic>.from(body);
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }
}

