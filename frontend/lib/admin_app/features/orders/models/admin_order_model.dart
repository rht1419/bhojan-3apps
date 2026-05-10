import 'package:bhojan_frontend/core/utils/api_datetime.dart';
import 'package:bhojan_frontend/features/orders/models/order_tracker_model.dart';

class AdminOrderModel {
  final String orderId;
  final String orderNumber;
  final String tenantId;
  final String tenantName;
  final String vendorId;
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
    required this.tenantId,
    required this.tenantName,
    required this.vendorId,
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
      orderId: json['order_id']?.toString() ?? '',
      orderNumber: json['order_number']?.toString() ?? '',
      tenantId: json['tenant_id']?.toString() ?? '',
      tenantName: json['tenant_name']?.toString() ?? '',
      vendorId: json['vendor_id']?.toString() ?? '',
      vendorName: json['vendor_name']?.toString() ?? '',
      userName: json['user_name']?.toString() ?? '',
      orderType: json['order_type']?.toString() ?? 'INSTANT',
      status: OrderStatus.values.firstWhere(
        (e) => e.name.toUpperCase() == (json['status'] as String? ?? 'PLACED').toUpperCase(),
        orElse: () => OrderStatus.placed,
      ),
      paymentStatus: json['payment_status']?.toString() ?? '',
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      placedAt: json['placed_at'] != null
          ? parseApiDateTimeToLocal(json['placed_at'].toString())
          : DateTime.now(),
      hasRefund: json['has_refund'] == true,
      items: (json['items'] as List?)
              ?.map((i) => AdminOrderItem.fromJson(Map<String, dynamic>.from(i)))
              .toList() ??
          const [],
      audit: (json['audit'] as List?)
              ?.map((a) => AdminAuditLog.fromJson(Map<String, dynamic>.from(a)))
              .toList() ??
          const [],
      internalNotes: (json['admin_notes'] as List?)
              ?.map((n) => AdminInternalNote.fromJson(Map<String, dynamic>.from(n)))
              .toList() ??
          const [],
    );
  }

  AdminOrderModel copyWith({
    String? orderId,
    String? orderNumber,
    String? tenantId,
    String? tenantName,
    String? vendorId,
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
      tenantId: tenantId ?? this.tenantId,
      tenantName: tenantName ?? this.tenantName,
      vendorId: vendorId ?? this.vendorId,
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
  final String id;
  final String note;
  final String addedBy;
  final DateTime addedAt;

  AdminInternalNote({required this.id, required this.note, required this.addedBy, required this.addedAt});

  factory AdminInternalNote.fromJson(Map<String, dynamic> json) {
    return AdminInternalNote(
      id: json['id']?.toString() ?? '',
      note: json['note']?.toString() ?? '',
      addedBy: json['added_by']?.toString() ?? 'Admin',
      addedAt: json['added_at'] != null
          ? parseApiDateTimeToLocal(json['added_at'].toString())
          : DateTime.now(),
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
      name: json['name']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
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
      action: json['action']?.toString() ?? '',
      changedBy: json['changed_by_role']?.toString() ?? 'System',
      timestamp: json['changed_at'] != null
          ? parseApiDateTimeToLocal(json['changed_at'].toString())
          : DateTime.now(),
      metadata: Map<String, dynamic>.from(json['metadata'] ?? {}),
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
