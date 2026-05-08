import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/core/api/api_client.dart';
import 'package:bhojan_frontend/core/api/api_endpoints.dart';
import 'package:bhojan_frontend/admin_app/features/orders/models/admin_order_model.dart';
import 'package:bhojan_frontend/features/auth/providers/auth_provider.dart';

class AdminOrdersService {
  final ApiClient _apiClient;

  AdminOrdersService(this._apiClient);

  Future<Map<String, dynamic>> listOrders({
    String? tenantId,
    String? vendorId,
    String? status,
    String? q,
    DateTimeRange? dateRange,
    int page = 1,
    int limit = 50,
  }) async {
    final Map<String, dynamic> query = {
      'page': page.toString(),
      'limit': limit.toString(),
    };

    if (tenantId != null && tenantId != 'ALL') query['tenant_id'] = tenantId;
    if (vendorId != null && vendorId != 'ALL') query['vendor_id'] = vendorId;
    if (status != null && status != 'ALL') query['status'] = status;
    if (q != null && q.isNotEmpty) query['q'] = q;
    
    if (dateRange != null) {
      query['from'] = dateRange.start.toIso8601String();
      query['to'] = dateRange.end.toIso8601String();
    }

    final response = await _apiClient.get(
      ApiEndpoints.adminOrders,
      queryParameters: query,
    );

    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] == true) {
      final data = resData['data'] as Map<String, dynamic>;
      final rows = (data['rows'] as List)
          .map((json) => AdminOrderModel.fromJson(json))
          .toList();
      final kpis = AdminOrderKPIs.fromJson(data['kpis'] as Map<String, dynamic>);
      final total = (data['pagination'] as Map<String, dynamic>)['total'] as int;

      return {
        'orders': rows,
        'kpis': kpis,
        'total': total,
      };
    }
    throw Exception(resData['message'] ?? 'Failed to load admin orders');
  }

  Future<AdminOrderModel> getOrderDetail(String orderId) async {
    final response = await _apiClient.get(ApiEndpoints.adminOrderById(orderId));
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] == true) {
      return AdminOrderModel.fromJson(resData['data'] as Map<String, dynamic>);
    }
    throw Exception(resData['message'] ?? 'Failed to load order detail');
  }

  Future<void> forceUpdateStatus(String orderId, String status, String reason) async {
    final response = await _apiClient.patch(
      ApiEndpoints.adminOrderStatus(orderId),
      data: {'status': status, 'reason': reason},
    );
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] != true) {
      throw Exception(resData['message'] ?? 'Failed to update status');
    }
  }

  Future<void> issueRefund(String orderId, double amount, String reason) async {
    final response = await _apiClient.post(
      ApiEndpoints.adminOrderRefund(orderId),
      data: {'amount': amount, 'reason': reason},
    );
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] != true) {
      throw Exception(resData['message'] ?? 'Failed to issue refund');
    }
  }

  Future<void> addAdminNote(String orderId, String note) async {
    final response = await _apiClient.post(
      ApiEndpoints.adminOrderNotes(orderId),
      data: {'note': note},
    );
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] != true) {
      throw Exception(resData['message'] ?? 'Failed to add note');
    }
  }
}

final adminOrdersServiceProvider = Provider<AdminOrdersService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AdminOrdersService(apiClient);
});
