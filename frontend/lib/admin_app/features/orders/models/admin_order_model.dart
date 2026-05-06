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
}

class AdminOrderItem {
  final String name;
  final int quantity;
  final double price;

  AdminOrderItem({required this.name, required this.quantity, required this.price});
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
}

class AdminOrderKPIs {
  final int totalActive;
  final int delayed;
  final int cancelled;
  final String avgPrepTime;

  AdminOrderKPIs({
    required this.totalActive,
    required this.delayed,
    required this.cancelled,
    required this.avgPrepTime,
  });

  factory AdminOrderKPIs.empty() => AdminOrderKPIs(
    totalActive: 0,
    delayed: 0,
    cancelled: 0,
    avgPrepTime: '0 min',
  );
}
