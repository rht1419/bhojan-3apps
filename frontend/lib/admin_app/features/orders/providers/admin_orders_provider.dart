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
    String? q,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final result = await _service.listOrders(
        tenantId: tenantId,
        vendorId: vendorId,
        status: status,
        dateRange: dateRange,
        q: q,
      );

      final tenants = <String>{'ALL', ...result.rows.map((e) => e.tenantName)}
          .where((e) => e.isNotEmpty)
          .toList();
      final vendors = <String>{'ALL', ...result.rows.map((e) => e.vendorName)}
          .where((e) => e.isNotEmpty)
          .toList();

      state = state.copyWith(
        orders: result.rows,
        kpis: result.kpis,
        availableTenants: tenants,
        availableVendors: vendors,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<AdminOrderModel?> getOrderDetail(String orderId) async {
    try {
      return await _service.getOrderDetail(orderId);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return null;
    }
  }

  Future<void> forceStatusUpdate(
      String orderId, OrderStatus newStatus, String reason) async {
    state = state.copyWith(isLoading: true);
    try {
      await _service.forceUpdateStatus(
        orderId: orderId,
        status: newStatus,
        reason: reason,
      );
      await loadOrders();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> addAdminNote(String orderId, String note) async {
    try {
      await _service.addAdminNote(orderId, note);
      await loadOrders();
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }
}

final adminOrdersProvider =
    StateNotifierProvider<AdminOrdersNotifier, AdminOrdersState>((ref) {
  final service = ref.watch(adminOrdersServiceProvider);
  return AdminOrdersNotifier(service);
});
