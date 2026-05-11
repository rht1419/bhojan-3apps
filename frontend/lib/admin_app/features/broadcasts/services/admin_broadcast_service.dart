import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/core/api/api_client.dart';
import 'package:bhojan_frontend/core/api/api_endpoints.dart';
import 'package:bhojan_frontend/admin_app/features/broadcasts/models/admin_broadcast_model.dart';
import 'package:bhojan_frontend/features/auth/providers/auth_provider.dart';

class AdminBroadcastService {
  final ApiClient _apiClient;

  AdminBroadcastService(this._apiClient);

  Future<List<AdminBroadcastModel>> listBroadcasts() async {
    final response = await _apiClient.get(ApiEndpoints.adminBroadcasts);
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] == true) {
      final data = resData['data'] as Map<String, dynamic>;
      return (data['data'] as List)
          .map((json) => AdminBroadcastModel.fromJson(json))
          .toList();
    }
    throw Exception(resData['message'] ?? 'Failed to load broadcasts');
  }

  Future<void> createBroadcast(Map<String, dynamic> data) async {
    // Transform frontend data to match backend CreateBroadcastDto
    final payload = {
      'title': data['title'],
      'body': data['body'],
      'channels': data['channels'] ?? ['PUSH'],
      'segment': {
        'type': data['segmentType'],
        'tenant_id': data['tenantId'],
        'vendor_id': data['vendorId'],
        'role': data['role'],
      },
      'deep_link': data['deepLink'],
      'schedule_at': data['scheduleAt']?.toIso8601String(),
    };

    final response = await _apiClient.post(
      ApiEndpoints.adminBroadcast,
      data: payload,
    );
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] != true) {
      throw Exception(resData['message'] ?? 'Failed to create broadcast');
    }
  }

  Future<Map<String, dynamic>> getBroadcastReport(String id) async {
    final response = await _apiClient.get(ApiEndpoints.adminBroadcastReport(id));
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] == true) {
      return resData['data'] as Map<String, dynamic>;
    }
    throw Exception(resData['message'] ?? 'Failed to load report');
  }

  Future<Map<String, dynamic>> getTargetCount({
    required String type,
    String? tenantId,
    String? vendorId,
    String? role,
    List<String>? channels,
  }) async {
    final query = {
      'type': type,
      if (tenantId != null) 'tenant_id': tenantId,
      if (vendorId != null) 'vendor_id': vendorId,
      if (role != null) 'role': role,
      if (channels != null && channels.isNotEmpty) 'channels': channels.join(','),
    };

    final response = await _apiClient.get(
      ApiEndpoints.adminBroadcastTargetCount,
      queryParameters: query,
    );

    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] == true) {
      return resData['data'] as Map<String, dynamic>;
    }
    throw Exception(resData['message'] ?? 'Failed to get target count');
  }

  Future<void> deleteBroadcast(String id) async {
    final response = await _apiClient.delete('${ApiEndpoints.adminBroadcast}/$id');
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] != true) {
      throw Exception(resData['message'] ?? 'Failed to delete broadcast');
    }
  }
}

final adminBroadcastServiceProvider = Provider<AdminBroadcastService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AdminBroadcastService(apiClient);
});
