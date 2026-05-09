import 'order_tracker_model.dart';

export 'order_tracker_model.dart' show OrderStatus;

enum OrderCategory { active, past, upcoming }

enum DeliveryType { dineIn, takeaway, deskDelivery }

num? _asNum(dynamic value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value);
  return null;
}

DeliveryType deliveryTypeFromString(String? raw) {
  switch (raw) {
    case 'DINE_IN':
      return DeliveryType.dineIn;
    case 'TAKEAWAY':
      return DeliveryType.takeaway;
    case 'DESK_DELIVERY':
      return DeliveryType.deskDelivery;
    default:
      return DeliveryType.dineIn;
  }
}

OrderStatus orderStatusFromString(String? raw) {
  switch (raw?.toLowerCase()) {
    case 'placed':
      return OrderStatus.placed;
    case 'accepted':
      return OrderStatus.accepted;
    case 'preparing':
      return OrderStatus.preparing;
    case 'ready':
      return OrderStatus.ready;
    case 'completed':
      return OrderStatus.completed;
    case 'cancelled':
      return OrderStatus.cancelled;
    case 'rejected':
      return OrderStatus.rejected;
    default:
      return OrderStatus.placed;
  }
}

double _progressForStatus(OrderStatus status) {
  switch (status) {
    case OrderStatus.placed:
      return 0.1;
    case OrderStatus.accepted:
      return 0.3;
    case OrderStatus.preparing:
      return 0.6;
    case OrderStatus.ready:
      return 0.9;
    case OrderStatus.completed:
      return 1.0;
    default:
      return 0.0;
  }
}

class OrderSummary {
  final String orderId;
  final String orderNumber; // e.g. BHO-847291
  final String vendorName;
  final String vendorLogoUrl;
  final DateTime placedAt; // was orderTime
  final int itemCount;
  final double totalAmount;
  final OrderStatus status;
  final OrderCategory category;
  final DeliveryType deliveryType;
  final String? deliveryAddress;
  final bool hasRating;
  final String? type; // INSTANT | PRE_ORDER | BULK | RECURRING

  double get progress => _progressForStatus(status);

  OrderSummary({
    required this.orderId,
    this.orderNumber = '',
    required this.vendorName,
    this.vendorLogoUrl = '',
    required this.placedAt,
    required this.itemCount,
    required this.totalAmount,
    required this.status,
    required this.category,
    this.deliveryType = DeliveryType.dineIn,
    this.deliveryAddress,
    this.hasRating = false,
    this.type,
  });

  // Keep legacy alias so existing screens don't break
  DateTime get orderTime => placedAt;

  factory OrderSummary.fromJson(Map<String, dynamic> json) {
    final status = orderStatusFromString(json['status'] as String?);
    final isActive = status == OrderStatus.placed ||
        status == OrderStatus.accepted ||
        status == OrderStatus.preparing ||
        status == OrderStatus.ready;

    return OrderSummary(
      orderId: json['id'] as String? ?? '',
      orderNumber: json['order_number'] as String? ?? '',
      vendorName: (json['vendor']?['business_name'] ??
              json['vendor_name'] ??
              '') as String,
      vendorLogoUrl: json['vendor']?['logo_url'] as String? ?? '',
      placedAt: json['placed_at'] != null
          ? DateTime.parse(json['placed_at'] as String)
          : DateTime.now(),
      itemCount: _asNum(json['items_count'])?.toInt() ??
          _asNum(json['item_count'])?.toInt() ??
          ((json['items'] as List?)?.length ?? 0),
      totalAmount: _asNum(json['grand_total'])?.toDouble() ??
          _asNum(json['total_amount'])?.toDouble() ??
          0.0,
      status: status,
      category: isActive ? OrderCategory.active : OrderCategory.past,
      deliveryType:
          deliveryTypeFromString(json['delivery_type'] as String?),
      deliveryAddress: json['delivery_address'] as String?,
      hasRating: json['has_rating'] as bool? ?? false,
      type: json['type'] as String?,
    );
  }
}

/// Full order detail returned by EP-110 GET /orders/:id
class OrderDetail extends OrderSummary {
  final List<OrderDetailItem> items;
  final double subtotal;
  final double tax;
  final double grandTotal;
  final String paymentMethod;
  final String? notes;
  final DateTime? scheduledFor;
  final List<OrderStatusHistoryEntry> statusHistory;

  OrderDetail({
    required super.orderId,
    super.orderNumber,
    required super.vendorName,
    super.vendorLogoUrl,
    required super.placedAt,
    required super.itemCount,
    required super.totalAmount,
    required super.status,
    required super.category,
    super.deliveryType,
    super.deliveryAddress,
    super.hasRating,
    super.type,
    this.items = const [],
    this.subtotal = 0.0,
    this.tax = 0.0,
    this.grandTotal = 0.0,
    this.paymentMethod = 'CASH',
    this.notes,
    this.scheduledFor,
    this.statusHistory = const [],
  });

  factory OrderDetail.fromJson(Map<String, dynamic> json) {
    final base = OrderSummary.fromJson(json);
    final rawItems = (json['items'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final rawHistory =
        (json['status_history'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    return OrderDetail(
      orderId: base.orderId,
      orderNumber: base.orderNumber,
      vendorName: base.vendorName,
      vendorLogoUrl: base.vendorLogoUrl,
      placedAt: base.placedAt,
      itemCount: base.itemCount,
      totalAmount: base.totalAmount,
      status: base.status,
      category: base.category,
      deliveryType: base.deliveryType,
      deliveryAddress: base.deliveryAddress,
      hasRating: base.hasRating,
      type: base.type,
      items: rawItems.map(OrderDetailItem.fromJson).toList(),
      subtotal: _asNum(json['subtotal'])?.toDouble() ?? 0.0,
      tax: _asNum(json['tax'] ?? json['tax_amount'])?.toDouble() ?? 0.0,
      grandTotal:
          _asNum(json['grand_total'] ?? json['total_amount'])?.toDouble() ??
              0.0,
      paymentMethod: json['payment_method'] as String? ?? 'CASH',
      notes: json['notes'] is String
          ? json['notes'] as String
          : (json['notes'] is Map<String, dynamic>
              ? (json['notes']['instructions'] as String?)
              : null),
      scheduledFor: json['scheduled_for'] != null
          ? DateTime.tryParse(json['scheduled_for'] as String)
          : null,
      statusHistory: rawHistory.map(OrderStatusHistoryEntry.fromJson).toList(),
    );
  }
}

class OrderDetailItem {
  final String id;
  final String name;
  final int quantity;
  final double unitPrice;
  final double subtotal;
  final String? notes;
  final String? variantName;

  OrderDetailItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
    this.notes,
    this.variantName,
  });

  factory OrderDetailItem.fromJson(Map<String, dynamic> json) {
    final qty = _asNum(json['quantity'])?.toInt() ?? 1;
    final up = _asNum(json['unit_price'])?.toDouble() ?? 0.0;
    return OrderDetailItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      quantity: qty,
      unitPrice: up,
      subtotal: _asNum(json['subtotal'])?.toDouble() ?? up * qty,
      notes: json['notes'] as String?,
      variantName: json['variant_name'] as String?,
    );
  }
}

class OrderStatusHistoryEntry {
  final OrderStatus status;
  final DateTime changedAt;
  final String? changedBy;

  OrderStatusHistoryEntry({
    required this.status,
    required this.changedAt,
    this.changedBy,
  });

  factory OrderStatusHistoryEntry.fromJson(Map<String, dynamic> json) {
    return OrderStatusHistoryEntry(
      status: orderStatusFromString(
        (json['status'] ?? json['to_status']) as String?,
      ),
      changedAt: DateTime.parse(json['changed_at'] as String),
      changedBy: json['changed_by'] as String?,
    );
  }
}
