import 'order_model.dart' show DeliveryType;

export 'order_model.dart' show DeliveryType;

num? _asNum(dynamic value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value);
  return null;
}

enum OrderStatus {
  placed,
  accepted,
  preparing,
  ready,
  completed,
  cancelled,
  rejected,
}

class OrderTrackerState {
  final String orderId;
  final String orderNumber;
  final OrderStatus currentStatus;
  final String vendorName;
  final List<OrderItem> items;
  final DateTime estimatedReadyTime;
  final Map<OrderStatus, DateTime> timeline;
  final int? etaMins;
  final DeliveryType deliveryType;
  final String? deliveryAddress;
  final double totalAmount;
  final String? rejectionReason;
  final bool hasBeenEdited;
  final DateTime? placedAt;

  OrderTrackerState({
    required this.orderId,
    this.orderNumber = '',
    required this.currentStatus,
    required this.vendorName,
    required this.items,
    required this.estimatedReadyTime,
    required this.timeline,
    this.etaMins,
    this.deliveryType = DeliveryType.dineIn,
    this.deliveryAddress,
    required this.totalAmount,
    this.rejectionReason,
    this.hasBeenEdited = false,
    this.placedAt,
  });

  double get subtotal => items.fold(0, (sum, item) => sum + item.totalPrice);
  double get tax => subtotal * 0.05;
  double get platformFee => 2.99;
  double get grandTotal => totalAmount > 0 ? totalAmount : subtotal + tax + platformFee;

  OrderTrackerState copyWith({
    String? orderId,
    String? orderNumber,
    OrderStatus? currentStatus,
    String? vendorName,
    List<OrderItem>? items,
    DateTime? estimatedReadyTime,
    Map<OrderStatus, DateTime>? timeline,
    int? etaMins,
    DeliveryType? deliveryType,
    String? deliveryAddress,
    double? totalAmount,
    String? rejectionReason,
    bool? hasBeenEdited,
    DateTime? placedAt,
  }) {
    return OrderTrackerState(
      orderId: orderId ?? this.orderId,
      orderNumber: orderNumber ?? this.orderNumber,
      currentStatus: currentStatus ?? this.currentStatus,
      vendorName: vendorName ?? this.vendorName,
      items: items ?? this.items,
      estimatedReadyTime: estimatedReadyTime ?? this.estimatedReadyTime,
      timeline: timeline ?? this.timeline,
      etaMins: etaMins ?? this.etaMins,
      deliveryType: deliveryType ?? this.deliveryType,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      totalAmount: totalAmount ?? this.totalAmount,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      hasBeenEdited: hasBeenEdited ?? this.hasBeenEdited,
      placedAt: placedAt ?? this.placedAt,
    );
  }
}

class OrderItem {
  final String id;
  final String name;
  final int quantity;
  final double unitPrice;
  final String? instructions;

  OrderItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.instructions,
  });

  double get totalPrice => unitPrice * quantity;

  static String _firstNonEmptyString(List<dynamic> values, {String fallback = ''}) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return fallback;
  }

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    final menuItemData = json['menu_item'] is Map<String, dynamic>
        ? json['menu_item'] as Map<String, dynamic>
        : null;
    final itemData = json['item'] is Map<String, dynamic>
        ? json['item'] as Map<String, dynamic>
        : null;
    return OrderItem(
      id: json['id'] as String? ?? '',
      name: _firstNonEmptyString([
        json['name'],
        json['item_name'],
        json['title'],
        menuItemData?['name'],
        menuItemData?['item_name'],
        itemData?['name'],
        itemData?['item_name'],
      ], fallback: 'Item'),
      quantity: _asNum(json['quantity'])?.toInt() ?? 1,
      unitPrice: _asNum(json['unit_price'])?.toDouble() ?? 0.0,
      instructions: json['notes'] as String?,
    );
  }

  OrderItem copyWith({
    String? id,
    String? name,
    int? quantity,
    double? unitPrice,
    String? instructions,
  }) {
    return OrderItem(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      instructions: instructions ?? this.instructions,
    );
  }
}




