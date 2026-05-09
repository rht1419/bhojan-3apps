import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/features/orders/models/order_tracker_model.dart';
import 'package:bhojan_frontend/admin_app/features/orders/models/admin_order_model.dart';
import 'package:bhojan_frontend/admin_app/features/orders/services/admin_orders_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FilterOption {
  final String id;
  final String name;
  const FilterOption({required this.id, required this.name});
}

class AdminOrdersState {
  final List<AdminOrderModel> orders;
  final AdminOrderKPIs kpis;
  final List<FilterOption> availableTenants;
  final List<FilterOption> availableVendors;
  final bool isLoading;
  final String? error;
  final String? tenantFilter;
  final String? vendorFilter;
  final String? statusFilter;
  final DateTimeRange? dateFilter;

  AdminOrdersState({
    required this.orders,
    required this.kpis,
    List<FilterOption>? availableTenants,
    List<FilterOption>? availableVendors,
    this.isLoading = false,
    this.error,
    this.tenantFilter,
    this.vendorFilter,
    this.statusFilter,
    this.dateFilter,
  })  : availableTenants = availableTenants ?? const [FilterOption(id: 'ALL', name: 'ALL')],
        availableVendors = availableVendors ?? const [FilterOption(id: 'ALL', name: 'ALL')];

  AdminOrdersState copyWith({
    List<AdminOrderModel>? orders,
    AdminOrderKPIs? kpis,
    List<FilterOption>? availableTenants,
    List<FilterOption>? availableVendors,
    bool? isLoading,
    String? error,
    String? tenantFilter,
    String? vendorFilter,
    String? statusFilter,
    DateTimeRange? dateFilter,
  }) {
    return AdminOrdersState(
      orders: orders ?? this.orders,
      kpis: kpis ?? this.kpis,
      availableTenants: availableTenants ?? this.availableTenants,
      availableVendors: availableVendors ?? this.availableVendors,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      tenantFilter: tenantFilter ?? this.tenantFilter,
      vendorFilter: vendorFilter ?? this.vendorFilter,
      statusFilter: statusFilter ?? this.statusFilter,
      dateFilter: dateFilter ?? this.dateFilter,
    );
  }
}

class AdminOrdersNotifier extends StateNotifier<AdminOrdersState> {
  final AdminOrdersService _service;
  RealtimeChannel? _channel;

  AdminOrdersNotifier(this._service)
      : super(AdminOrdersState(orders: [], kpis: AdminOrderKPIs.empty())) {
    loadOrders();
    _subscribeToRealtime();
  }

  void _subscribeToRealtime() {
    try {
      final supabase = Supabase.instance.client;
      _channel = supabase.channel('admin:orders');
      
      _channel!
        .onBroadcast(
          event: 'ORDER_UPDATED',
          callback: (payload) {
            debugPrint('[Realtime] Order updated: $payload');
            refresh();
          },
        )
        .onBroadcast(
          event: 'ORDER_ASSIGNED',
          callback: (payload) {
            debugPrint('[Realtime] Order assigned: $payload');
            refresh();
          },
        )
        .onBroadcast(
          event: 'ORDER_REFUNDED',
          callback: (payload) {
            debugPrint('[Realtime] Order refunded: $payload');
            refresh();
          },
        )
        .onBroadcast(
          event: 'NOTE_ADDED',
          callback: (payload) {
            debugPrint('[Realtime] Note added: $payload');
            refresh();
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          callback: (payload) {
            debugPrint('[Realtime] DB Change: ${payload.eventType}');
            refresh();
          },
        )
        .subscribe();
    } catch (e) {
      debugPrint('[Realtime] Failed to subscribe: $e');
    }
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> loadOrders({
    String? tenantId,
    String? vendorId,
    String? status,
    DateTimeRange? dateRange,
    String? q,
  }) async {
    state = state.copyWith(
      isLoading: true, 
      error: null,
      tenantFilter: tenantId,
      vendorFilter: vendorId,
      statusFilter: status,
      dateFilter: dateRange,
    );
    try {
      final result = await _service.listOrders(
        tenantId: state.tenantFilter,
        vendorId: state.vendorFilter,
        status: state.statusFilter,
        dateRange: state.dateFilter,
        q: q,
      );

      final tenants = {
        'ALL': const FilterOption(id: 'ALL', name: 'ALL'),
        ...Map.fromEntries(state.availableTenants.map((e) => MapEntry(e.id, e))),
        ...Map.fromEntries(result.rows.map((e) => MapEntry(e.tenantId, FilterOption(id: e.tenantId, name: e.tenantName))))
      }.values.toList();

      final vendors = {
        'ALL': const FilterOption(id: 'ALL', name: 'ALL'),
        ...Map.fromEntries(state.availableVendors.map((e) => MapEntry(e.id, e))),
        ...Map.fromEntries(result.rows.map((e) => MapEntry(e.vendorId, FilterOption(id: e.vendorId, name: e.vendorName))))
      }.values.toList();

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

  Future<void> refreshOrderDetail(String orderId) async {
    try {
      final updatedOrder = await _service.getOrderDetail(orderId);
      if (updatedOrder != null) {
        _updateOrderInState(updatedOrder);
      }
    } catch (e) {
      debugPrint('Error refreshing order detail: $e');
    }
  }

  Future<void> forceStatusUpdate(String orderId, OrderStatus status, String reason) async {
    try {
      state = state.copyWith(isLoading: true, error: null);
      await _service.forceUpdateStatus(orderId, status.name.toUpperCase(), reason);
      final updatedOrder = await _service.getOrderDetail(orderId);
      if (updatedOrder != null) {
        _updateOrderInState(updatedOrder);
      }
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> issueRefund(String orderId, double amount, String reason) async {
    try {
      state = state.copyWith(isLoading: true, error: null);
      await _service.issueRefund(orderId, amount, reason);
      final updatedOrder = await _service.getOrderDetail(orderId);
      if (updatedOrder != null) {
        _updateOrderInState(updatedOrder);
      }
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> addAdminNote(String orderId, String note) async {
    try {
      state = state.copyWith(isLoading: true, error: null);
      await _service.addAdminNote(orderId, note);
      final updatedOrder = await _service.getOrderDetail(orderId);
      if (updatedOrder != null) {
        _updateOrderInState(updatedOrder);
      }
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> deleteAdminNote(String orderId, String noteId) async {
    try {
      state = state.copyWith(isLoading: true, error: null);
      await _service.deleteAdminNote(noteId);
      final updatedOrder = await _service.getOrderDetail(orderId);
      if (updatedOrder != null) {
        _updateOrderInState(updatedOrder);
      }
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void _updateOrderInState(AdminOrderModel updatedOrder) {
    final index = state.orders.indexWhere((o) => o.orderId == updatedOrder.orderId);
    if (index != -1) {
      final newOrders = [...state.orders];
      newOrders[index] = updatedOrder;
      state = state.copyWith(orders: newOrders);
    } else {
      state = state.copyWith(orders: [updatedOrder, ...state.orders]);
    }
  }

  Future<void> refresh() async {
    return loadOrders(
      tenantId: state.tenantFilter,
      vendorId: state.vendorFilter,
      status: state.statusFilter,
      dateRange: state.dateFilter,
    );
  }

  void init() {
    state = state.copyWith(error: null);
  }
}

final adminOrdersProvider =
    StateNotifierProvider<AdminOrdersNotifier, AdminOrdersState>((ref) {
  final service = ref.watch(adminOrdersServiceProvider);
  return AdminOrdersNotifier(service);
});
