import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_item.dart';

class VendorOrderModel {
  final String id;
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

  VendorOrderModel({
    required this.id,
    required this.createdAt,
    required this.itemsCount,
    required this.amount,
    required this.status,
    required this.orderType,
    this.eta = '15m',
    this.isVegetarian = true,
    this.dietaryTags = const [],
    this.bulkErrorMessage,
    this.customerName = 'Customer A',
    this.specialNotes,
    this.items = const [],
    this.subtotal = 0.0,
    this.taxes = 0.0,
    this.deliveryFee = 0.0,
  });

  String get timeElapsed {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inHours > 0) return '${diff.inHours}h ${diff.inMinutes % 60}m';
    return '${diff.inMinutes}m';
  }

  VendorOrderModel copyWith({
    String? id,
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
  }) {
    return VendorOrderModel(
      id: id ?? this.id,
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
    );
  }
}
