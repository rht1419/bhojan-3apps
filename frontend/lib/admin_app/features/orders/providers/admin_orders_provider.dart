import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/features/orders/models/order_tracker_model.dart';
import 'package:bhojan_frontend/admin_app/features/orders/models/admin_order_model.dart';
import 'package:bhojan_frontend/admin_app/features/orders/services/admin_orders_service.dart';

class AdminOrdersState {
  final List<AdminOrderModel> orders;
  final AdminOrderKPIs kpis;
  final List<String> availableTenants;
  final List<String> availableVendors;
  final bool isLoading;
  final String? error;

  AdminOrdersState({
    required this.orders,
    required this.kpis,
    List<String>? availableTenants,
    List<String>? availableVendors,
    this.isLoading = false,
    this.error,
  })  : availableTenants = availableTenants ?? const ['ALL'],
        availableVendors = availableVendors ?? const ['ALL'];

  AdminOrdersState copyWith({
    List<AdminOrderModel>? orders,
    AdminOrderKPIs? kpis,
    List<String>? availableTenants,
    List<String>? availableVendors,
    bool? isLoading,
    String? error,
  }) {
    return AdminOrdersState(
      orders: orders ?? this.orders,
      kpis: kpis ?? this.kpis,
      availableTenants: availableTenants ?? this.availableTenants,
      availableVendors: availableVendors ?? this.availableVendors,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class AdminOrdersNotifier extends StateNotifier<AdminOrdersState> {
  final AdminOrdersService _service;

  AdminOrdersNotifier(this._service)
      : super(AdminOrdersState(orders: [], kpis: AdminOrderKPIs.empty())) {
    loadOrders();
  }

  Future<void> loadOrders({
    String? tenantId,
    String? vendorId,
    String? status,
    DateTimeRange? dateRange,
  }) async {
    state = state.copyWith(isLoading: true);
    try {
      final result = await _service.listOrders(
        tenantId: tenantId,
        vendorId: vendorId,
        status: status,
        dateRange: dateRange,
      );
      final tenants = <String>{'ALL', ...result.rows.map((e) => e.tenantName)}
          .where((e) => e.isNotEmpty)
          .toList();
      final vendors = <String>{'ALL', ...result.rows.map((e) => e.vendorName)}
          .where((e) => e.isNotEmpty)
          .toList();
      final cancelledCount =
          result.rows.where((o) => o.status == OrderStatus.cancelled).length;

      state = state.copyWith(
        orders: result.rows,
        kpis: AdminOrderKPIs(
          totalActive: result.kpis.totalActive,
          delayed: result.kpis.delayed,
          cancelled: cancelledCount,
          avgPrepTime: result.kpis.avgPrepTime,
        ),
        availableTenants: tenants,
        availableVendors: vendors,
        isLoading: false,
        error: null,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load admin orders.',
      );
    }
  }

  Future<void> forceStatusUpdate(String orderId, OrderStatus newStatus, String reason) async {
    state = state.copyWith(isLoading: true);
    try {
      await _service.forceStatusUpdate(
        orderId: orderId,
        status: newStatus,
        reason: reason,
      );
      await loadOrders();
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to update order status.',
      );
    }
  }
}

final adminOrdersProvider = StateNotifierProvider<AdminOrdersNotifier, AdminOrdersState>((ref) {
  return AdminOrdersNotifier(ref.read(adminOrdersServiceProvider));
});
