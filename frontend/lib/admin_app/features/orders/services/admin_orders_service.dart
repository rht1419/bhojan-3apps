import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/core/api/api_client.dart';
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
  final ApiClient _client;
  AdminOrdersService(this._client);

  Future<AdminOrdersListResult> listOrders({
    String? tenantId,
    String? vendorId,
    String? status,
    DateTimeRange? dateRange,
    int page = 1,
    int limit = 50,
  }) async {
    final res = await _client.get('/admin/orders', queryParameters: {
      if (tenantId != null && tenantId != 'ALL') 'tenant_id': tenantId,
      if (vendorId != null && vendorId != 'ALL') 'vendor_id': vendorId,
      if (status != null && status != 'ALL') 'status': status.toUpperCase(),
      if (dateRange != null) 'from': dateRange.start.toIso8601String(),
      if (dateRange != null) 'to': dateRange.end.toIso8601String(),
      'page': page,
      'limit': limit,
    });

    final body = res.data as Map<String, dynamic>;
    final data = body['data'] as Map<String, dynamic>;
    final rowsRaw = (data['rows'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final kpisRaw = (data['kpis'] as Map?)?.cast<String, dynamic>() ?? {};
    final paginationRaw =
        (data['pagination'] as Map?)?.cast<String, dynamic>() ?? {};

    final rows = rowsRaw.map(_toAdminOrderModel).toList();
    final kpis = AdminOrderKPIs(
      totalActive: _asInt(kpisRaw['total_orders']),
      delayed: 0,
      cancelled: 0,
      avgPrepTime: '${_asNum(kpisRaw['completion_rate_pct']).toStringAsFixed(1)}%',
    );

    return AdminOrdersListResult(
      rows: rows,
      kpis: kpis,
      total: _asInt(paginationRaw['total']),
    );
  }

  Future<void> forceStatusUpdate({
    required String orderId,
    required OrderStatus status,
    required String reason,
  }) async {
    await _client.dio.patch(
      '/admin/orders/$orderId/status',
      data: {
        'status': status.name.toUpperCase(),
        if (reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  }

  Future<void> issueRefund({
    required String orderId,
    required double amount,
    String? reason,
  }) async {
    await _client.post(
      '/admin/orders/$orderId/refund',
      data: {
        'amount': amount,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  }

  AdminOrderModel _toAdminOrderModel(Map<String, dynamic> row) {
    final rawStatus = (row['status'] ?? '').toString().toLowerCase();
    final status = switch (rawStatus) {
      'placed' => OrderStatus.placed,
      'accepted' => OrderStatus.accepted,
      'preparing' => OrderStatus.preparing,
      'ready' => OrderStatus.ready,
      'completed' => OrderStatus.completed,
      'cancelled' => OrderStatus.cancelled,
      'rejected' => OrderStatus.cancelled,
      _ => OrderStatus.placed,
    };

    return AdminOrderModel(
      orderId: (row['order_id'] ?? '').toString(),
      orderNumber: (row['order_number'] ?? '').toString(),
      tenantName: (row['tenant_name'] ?? '').toString(),
      vendorName: (row['vendor_name'] ?? '').toString(),
      userName: (row['user_name'] ?? '').toString(),
      orderType: (row['type'] ?? row['order_type'] ?? 'INSTANT').toString(),
      status: status,
      paymentStatus: (row['payment_status'] ?? '').toString(),
      totalAmount: _asNum(row['total_amount']),
      placedAt: DateTime.tryParse((row['placed_at'] ?? '').toString()) ??
          DateTime.now(),
      hasRefund: row['has_refund'] == true,
    );
  }

  static int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static double _asNum(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
}

final adminOrdersServiceProvider = Provider<AdminOrdersService>((ref) {
  return AdminOrdersService(ref.read(apiClientProvider));
});

