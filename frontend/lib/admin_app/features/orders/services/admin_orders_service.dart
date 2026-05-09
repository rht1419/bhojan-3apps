import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/core/api/api_client.dart';
import 'package:bhojan_frontend/core/api/api_endpoints.dart';
import 'package:bhojan_frontend/features/orders/models/order_tracker_model.dart';
import 'package:bhojan_frontend/admin_app/features/orders/models/admin_order_model.dart';
import 'package:bhojan_frontend/features/auth/providers/auth_provider.dart';

class AdminOrdersListResult {
  final List<AdminOrderModel> rows;
  final AdminOrderKPIs kpis;
  final int total;

  const AdminOrdersListResult({
    required this.rows,
    required this.kpis,
    required this.total,
  });
}

class AdminOrdersService {
  final ApiClient _apiClient;

  AdminOrdersService(this._apiClient);

  Future<AdminOrdersListResult> listOrders({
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
    if (status != null && status != 'ALL') {
      if (status == 'ACTIVE') {
        query['status'] = 'PLACED,ACCEPTED,PREPARING,READY';
      } else {
        query['status'] = status.toUpperCase();
      }
    }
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
      final rowsRaw = (data['rows'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      final kpisRaw = (data['kpis'] as Map?)?.cast<String, dynamic>() ?? {};
      final paginationRaw = (data['pagination'] as Map?)?.cast<String, dynamic>() ?? {};

      final rows = rowsRaw.map((json) => AdminOrderModel.fromJson(json)).toList();
      final kpis = AdminOrderKPIs.fromJson(kpisRaw);
      final total = paginationRaw['total'] as int? ?? 0;

      return AdminOrdersListResult(
        rows: rows,
        kpis: kpis,
        total: total,
      );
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
    final Map<String, dynamic> payload = {'status': status};
    if (reason.trim().length >= 3) {
      payload['reason'] = reason.trim();
    }

    final response = await _apiClient.patch(
      ApiEndpoints.adminOrderStatus(orderId),
      data: payload,
    );
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] != true) {
      throw Exception(resData['message'] ?? 'Failed to update status');
    }
  }

  // Overloaded for compatibility with OrderStatus enum
  Future<void> forceStatusUpdate({
    required String orderId,
    required OrderStatus status,
    required String reason,
  }) async {
    return forceUpdateStatus(orderId, status.name.toUpperCase(), reason);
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

  Future<void> deleteAdminNote(String noteId) async {
    final response = await _apiClient.delete(
      '${ApiEndpoints.adminOrders}/notes/$noteId',
    );
    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] != true) {
      throw Exception(resData['message'] ?? 'Failed to delete note');
    }
  }

  Future<Map<String, dynamic>> exportOrders({
    String? tenantId,
    String? vendorId,
    String? status,
    DateTimeRange? dateRange,
  }) async {
    final Map<String, dynamic> query = {};
    if (tenantId != null && tenantId != 'ALL') query['tenant_id'] = tenantId;
    if (vendorId != null && vendorId != 'ALL') query['vendor_id'] = vendorId;
    if (status != null && status != 'ALL') query['status'] = status.toUpperCase();
    if (dateRange != null) {
      query['from'] = dateRange.start.toIso8601String();
      query['to'] = dateRange.end.toIso8601String();
    }

    final response = await _apiClient.get(
      '${ApiEndpoints.adminOrders}/export',
      queryParameters: query,
    );

    final resData = response.data as Map<String, dynamic>;
    if (resData['success'] == true) {
      return resData['data'] as Map<String, dynamic>;
    }
    throw Exception(resData['message'] ?? 'Failed to export orders');
  }
}

final adminOrdersServiceProvider = Provider<AdminOrdersService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return AdminOrdersService(apiClient);
});
