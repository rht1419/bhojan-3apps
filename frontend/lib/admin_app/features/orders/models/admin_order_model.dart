import 'package:bhojan_frontend/features/orders/models/order_tracker_model.dart';

class AdminOrderModel {
  final String orderId;
  final String orderNumber;
  final String tenantName;
  final String vendorName;
  final String userName;
  final String orderType; // INSTANT, PRE_ORDER, etc.
  final OrderStatus status;
  final String paymentStatus;
  final double totalAmount;
  final DateTime placedAt;
  final bool hasRefund;
  final List<AdminOrderItem> items;
  final List<AdminAuditLog> audit;
  final List<AdminInternalNote> internalNotes;

  AdminOrderModel({
    required this.orderId,
    required this.orderNumber,
    required this.tenantName,
    required this.vendorName,
    required this.userName,
    required this.orderType,
    required this.status,
    required this.paymentStatus,
    required this.totalAmount,
    required this.placedAt,
    this.hasRefund = false,
    this.items = const [],
    this.audit = const [],
    this.internalNotes = const [],
  });

  factory AdminOrderModel.fromJson(Map<String, dynamic> json) {
    return AdminOrderModel(
      orderId: json['order_id'] ?? '',
      orderNumber: json['order_number'] ?? '',
      tenantName: json['tenant_name'] ?? '',
      vendorName: json['vendor_name'] ?? '',
      userName: json['user_name'] ?? '',
      orderType: json['order_type'] ?? 'INSTANT',
      status: OrderStatus.values.firstWhere(
        (e) => e.name.toUpperCase() == (json['status'] as String).toUpperCase(),
        orElse: () => OrderStatus.placed,
      ),
      paymentStatus: json['payment_status'] ?? '',
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      placedAt: DateTime.parse(json['placed_at']),
      hasRefund: json['has_refund'] ?? false,
      items: (json['items'] as List?)
              ?.map((i) => AdminOrderItem.fromJson(i))
              .toList() ??
          const [],
      audit: (json['audit'] as List?)
              ?.map((a) => AdminAuditLog.fromJson(a))
              .toList() ??
          const [],
      internalNotes: (json['admin_notes'] as List?)
              ?.map((n) => AdminInternalNote.fromJson(n))
              .toList() ??
          const [],
    );
  }

  AdminOrderModel copyWith({
    String? orderId,
    String? orderNumber,
    String? tenantName,
    String? vendorName,
    String? userName,
    String? orderType,
    OrderStatus? status,
    String? paymentStatus,
    double? totalAmount,
    DateTime? placedAt,
    bool? hasRefund,
    List<AdminOrderItem>? items,
    List<AdminAuditLog>? audit,
    List<AdminInternalNote>? internalNotes,
  }) {
    return AdminOrderModel(
      orderId: orderId ?? this.orderId,
      orderNumber: orderNumber ?? this.orderNumber,
      tenantName: tenantName ?? this.tenantName,
      vendorName: vendorName ?? this.vendorName,
      userName: userName ?? this.userName,
      orderType: orderType ?? this.orderType,
      status: status ?? this.status,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      totalAmount: totalAmount ?? this.totalAmount,
      placedAt: placedAt ?? this.placedAt,
      hasRefund: hasRefund ?? this.hasRefund,
      items: items ?? this.items,
      audit: audit ?? this.audit,
      internalNotes: internalNotes ?? this.internalNotes,
    );
  }
}

class AdminInternalNote {
  final String note;
  final String addedBy;
  final DateTime addedAt;

  AdminInternalNote({required this.note, required this.addedBy, required this.addedAt});

  factory AdminInternalNote.fromJson(Map<String, dynamic> json) {
    return AdminInternalNote(
      note: json['note'] ?? '',
      addedBy: json['added_by'] ?? '',
      addedAt: DateTime.parse(json['added_at']),
    );
  }
}

class AdminOrderItem {
  final String name;
  final int quantity;
  final double price;

  AdminOrderItem({required this.name, required this.quantity, required this.price});

  factory AdminOrderItem.fromJson(Map<String, dynamic> json) {
    return AdminOrderItem(
      name: json['name'] ?? '',
      quantity: json['quantity'] ?? 0,
      price: (json['unit_price'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AdminAuditLog {
  final String action;
  final String changedBy;
  final DateTime timestamp;
  final Map<String, dynamic> metadata;

  AdminAuditLog({
    required this.action,
    required this.changedBy,
    required this.timestamp,
    required this.metadata,
  });

  factory AdminAuditLog.fromJson(Map<String, dynamic> json) {
    return AdminAuditLog(
      action: json['action'] ?? '',
      changedBy: json['changed_by_role'] ?? '',
      timestamp: DateTime.parse(json['changed_at']),
      metadata: json['metadata'] ?? {},
    );
  }
}

class AdminOrderKPIs {
  final int totalOrders;
  final double totalRevenue;
  final int pendingRefunds;
  final double completionRate;

  AdminOrderKPIs({
    required this.totalOrders,
    required this.totalRevenue,
    required this.pendingRefunds,
    required this.completionRate,
  });

  factory AdminOrderKPIs.fromJson(Map<String, dynamic> json) {
    return AdminOrderKPIs(
      totalOrders: json['total_orders'] ?? 0,
      totalRevenue: (json['total_revenue'] as num?)?.toDouble() ?? 0.0,
      pendingRefunds: json['pending_refunds'] ?? 0,
      completionRate: (json['completion_rate_pct'] as num?)?.toDouble() ?? 0.0,
    );
  }

  factory AdminOrderKPIs.empty() => AdminOrderKPIs(
    totalOrders: 0,
    totalRevenue: 0.0,
    pendingRefunds: 0,
    completionRate: 0.0,
  );
}
