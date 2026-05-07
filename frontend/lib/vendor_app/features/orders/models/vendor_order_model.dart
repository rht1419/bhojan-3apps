import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_item.dart';

class VendorOrderModel {
  final String id;
  final String orderNumber;
  final DateTime createdAt;
  final int itemsCount;
  final double amount;
  final OpsOrderStatus status;
  final String orderType;
  final String eta;
  final bool isVegetarian;
  final List<String> dietaryTags;
  final String? bulkErrorMessage;
  final String customerName;
  final String? specialNotes;
  final List<VendorOrderItem> items;
  final double subtotal;
  final double taxes;
  final double deliveryFee;
  final String deliveryType; // DINE_IN | TAKEAWAY | DESK_DELIVERY
  final String? deliveryAddress; // set when DESK_DELIVERY

  VendorOrderModel({
    required this.id,
    this.orderNumber = '',
    required this.createdAt,
    required this.itemsCount,
    required this.amount,
    required this.status,
    required this.orderType,
    this.eta = '15m',
    this.isVegetarian = true,
    this.dietaryTags = const [],
    this.bulkErrorMessage,
    this.customerName = 'Customer',
    this.specialNotes,
    this.items = const [],
    this.subtotal = 0.0,
    this.taxes = 0.0,
    this.deliveryFee = 0.0,
    this.deliveryType = 'DINE_IN',
    this.deliveryAddress,
  });

  String get timeElapsed {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inHours > 0) return '${diff.inHours}h ${diff.inMinutes % 60}m';
    return '${diff.inMinutes}m';
  }

  String get deliveryLabel {
    switch (deliveryType) {
      case 'TAKEAWAY':
        return '🥡 Takeaway — customer will collect';
      case 'DESK_DELIVERY':
        return '🏢 Deliver to: ${deliveryAddress ?? 'Desk'}';
      default:
        return '🪑 Dine In';
    }
  }

  factory VendorOrderModel.fromJson(Map<String, dynamic> json) {
    final rawItems =
        (json['items'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final rawTags =
        (json['dietary_tags'] as List?)?.cast<String>() ?? [];
    final statusStr = (json['status'] as String?)?.toLowerCase() ?? 'placed';
    final status = _statusFromString(statusStr);
    final rawEta = json['eta_mins'];
    final etaDisplay =
        rawEta != null ? '${rawEta}m' : (json['eta'] as String? ?? '—');

    return VendorOrderModel(
      id: json['id'] as String,
      orderNumber: json['order_number'] as String? ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      itemsCount: (json['items_count'] as num?)?.toInt() ?? rawItems.length,
      amount: (json['grand_total'] as num?)?.toDouble() ??
          (json['amount'] as num?)?.toDouble() ?? 0.0,
      status: status,
      orderType: json['type'] as String? ?? json['order_type'] as String? ?? 'INSTANT',
      eta: etaDisplay,
      isVegetarian: json['is_vegetarian'] as bool? ?? true,
      dietaryTags: rawTags,
      customerName: (json['user']?['full_name'] ??
              json['customer_name'] ??
              'Customer') as String,
      specialNotes: json['notes'] as String?,
      items: rawItems.map(VendorOrderItem.fromJson).toList().cast<VendorOrderItem>(),
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      taxes: (json['tax'] as num?)?.toDouble() ?? 0.0,
      deliveryFee: (json['delivery_fee'] as num?)?.toDouble() ?? 0.0,
      deliveryType: json['delivery_type'] as String? ?? 'DINE_IN',
      deliveryAddress: json['delivery_address'] as String?,
    );
  }

  VendorOrderModel copyWith({
    String? id,
    String? orderNumber,
    DateTime? createdAt,
    int? itemsCount,
    double? amount,
    OpsOrderStatus? status,
    String? orderType,
    String? eta,
    bool? isVegetarian,
    List<String>? dietaryTags,
    String? bulkErrorMessage,
    String? customerName,
    String? specialNotes,
    List<VendorOrderItem>? items,
    double? subtotal,
    double? taxes,
    double? deliveryFee,
    String? deliveryType,
    String? deliveryAddress,
  }) {
    return VendorOrderModel(
      id: id ?? this.id,
      orderNumber: orderNumber ?? this.orderNumber,
      createdAt: createdAt ?? this.createdAt,
      itemsCount: itemsCount ?? this.itemsCount,
      amount: amount ?? this.amount,
      status: status ?? this.status,
      orderType: orderType ?? this.orderType,
      eta: eta ?? this.eta,
      isVegetarian: isVegetarian ?? this.isVegetarian,
      dietaryTags: dietaryTags ?? this.dietaryTags,
      bulkErrorMessage: bulkErrorMessage ?? this.bulkErrorMessage,
      customerName: customerName ?? this.customerName,
      specialNotes: specialNotes ?? this.specialNotes,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      taxes: taxes ?? this.taxes,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      deliveryType: deliveryType ?? this.deliveryType,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
    );
  }

  static OpsOrderStatus _statusFromString(String raw) {
    switch (raw) {
      case 'placed':
        return OpsOrderStatus.placed;
      case 'accepted':
        return OpsOrderStatus.accepted;
      case 'preparing':
        return OpsOrderStatus.preparing;
      case 'ready':
        return OpsOrderStatus.ready;
      case 'completed':
        return OpsOrderStatus.completed;
      case 'rejected':
        return OpsOrderStatus.rejected;
      case 'cancelled':
        return OpsOrderStatus.cancelled;
      default:
        return OpsOrderStatus.placed;
    }
  }
}
