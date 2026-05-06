import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/features/orders/models/order_tracker_model.dart';
import 'package:bhojan_frontend/admin_app/features/orders/models/admin_order_model.dart';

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
  AdminOrdersNotifier() : super(AdminOrdersState(orders: [], kpis: AdminOrderKPIs.empty())) {
    loadOrders();
  }

  Future<void> loadOrders({
    String? tenantId,
    String? vendorId,
    String? status,
    DateTimeRange? dateRange,
  }) async {
    state = state.copyWith(isLoading: true);
    // Simulated EP-151
    await Future.delayed(const Duration(seconds: 1));
    
    final mockOrders = [
      AdminOrderModel(
        orderId: 'ORD-101',
        orderNumber: 'BHJ-20260506-0042',
        tenantName: 'Acme Corp',
        vendorName: 'Green Bites',
        userName: 'Nandan S',
        orderType: 'INSTANT',
        status: OrderStatus.completed,
        paymentStatus: 'PAID',
        totalAmount: 258.00,
        placedAt: DateTime.now().subtract(const Duration(hours: 2)),
        items: [AdminOrderItem(name: 'Paneer Butter Masala', quantity: 2, price: 180)],
        internalNotes: [AdminInternalNote(note: 'User reported slow delivery.', addedBy: 'System', addedAt: DateTime.now().subtract(const Duration(hours: 1)))],
      ),
      AdminOrderModel(
        orderId: 'ORD-102',
        orderNumber: 'BHJ-20260506-0043',
        tenantName: 'Globex Inc',
        vendorName: 'Spicy Garden',
        userName: 'Sarah K',
        orderType: 'PRE_ORDER',
        status: OrderStatus.preparing,
        paymentStatus: 'PAID',
        totalAmount: 120.00,
        placedAt: DateTime.now().subtract(const Duration(minutes: 45)),
        items: [AdminOrderItem(name: 'Veg Fried Rice', quantity: 1, price: 120)],
      ),
    ];

    final mockKPIs = AdminOrderKPIs(
      totalActive: 42,
      delayed: 5,
      cancelled: 3,
      avgPrepTime: '18 min',
    );

    final mockTenants = ['ALL', 'Acme Corp', 'Globex Inc', 'Soylent Corp', 'Initech'];
    final mockVendors = ['ALL', 'Green Bites', 'Spicy Garden', 'Urban Kitchen', 'Blue Tokai'];

    state = state.copyWith(
      orders: mockOrders, 
      kpis: mockKPIs, 
      availableTenants: mockTenants, 
      availableVendors: mockVendors, 
      isLoading: false
    );
  }

  Future<void> forceStatusUpdate(String orderId, OrderStatus newStatus, String reason) async {
    // Simulated EP-154
    state = state.copyWith(isLoading: true);
    await Future.delayed(const Duration(milliseconds: 800));
    
    final updatedOrders = state.orders.map((o) {
      if (o.orderId == orderId) {
        final newAudit = List<AdminAuditLog>.from(o.audit)
          ..add(AdminAuditLog(
            action: 'FORCE_STATUS',
            changedBy: 'Admin (SA)',
            timestamp: DateTime.now(),
            metadata: {'old_status': o.status.toString(), 'new_status': newStatus.toString(), 'reason': reason},
          ));
        return o.copyWith(status: newStatus, audit: newAudit);
      }
      return o;
    }).toList();

    state = state.copyWith(orders: updatedOrders, isLoading: false);
  }
}

final adminOrdersProvider = StateNotifierProvider<AdminOrdersNotifier, AdminOrdersState>((ref) {
  return AdminOrdersNotifier();
});
