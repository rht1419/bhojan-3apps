import 'package:bhojan_frontend/core/config/app_config.dart';
import 'package:bhojan_frontend/core/utils/api_datetime.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_item.dart';
import 'dart:convert';

num? _asNum(dynamic value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value);
  return null;
}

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
  final bool isPriority;
  final bool isPreOrder;
  final DateTime? scheduledFor;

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
    this.isPriority = false,
    this.isPreOrder = false,
    this.scheduledFor,
  });

  String get timeElapsed {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inHours > 0) return '${diff.inHours}h ${diff.inMinutes % 60}m';
    return '${diff.inMinutes}m';
  }

  /// Minutes remaining before auto-reject fires ([AppConfig.orderAutoRejectMinutes]).
  /// Only meaningful when status is placed.
  int get autoRejectMinsRemaining {
    final windowSec = AppConfig.orderAutoRejectMinutes * 60;
    final elapsed = DateTime.now().difference(createdAt).inSeconds;
    final remaining = windowSec - elapsed;
    return (remaining / 60).ceil().clamp(0, AppConfig.orderAutoRejectMinutes);
  }

  /// True when a PLACED order is in the last ~1/3 of the auto-reject window.
  bool get isApproachingTimeout {
    final m = AppConfig.orderAutoRejectMinutes;
    final threshold = m <= 15 ? 5 : 10;
    return autoRejectMinsRemaining <= threshold && autoRejectMinsRemaining > 0;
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
    final dynamicItems = (json['items'] as List?) ??
        (json['order_items'] as List?) ??
        (json['line_items'] as List?) ??
        (json['data'] is Map<String, dynamic>
            ? ((json['data'] as Map<String, dynamic>)['items'] as List?)
            : null) ??
        const [];
    final rawItems = dynamicItems
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final rawTags =
        (json['dietary_tags'] as List?)?.cast<String>() ?? [];
    final statusStr = (json['status'] as String?)?.toLowerCase() ?? 'placed';
    final status = _statusFromString(statusStr);
    final rawEta = json['eta_mins'] ?? json['eta_minutes'];
    final etaDisplay =
        rawEta != null ? '${rawEta}m' : (json['eta'] as String? ?? '—');

    String? parsedNotes;
    final rawNotes = json['notes'];
    if (rawNotes is String) {
      try {
        final decoded = jsonDecode(rawNotes);
        if (decoded is Map<String, dynamic>) {
          parsedNotes = decoded['instructions']?.toString() ?? rawNotes;
        } else {
          parsedNotes = rawNotes;
        }
      } catch (_) {
        parsedNotes = rawNotes;
      }
    } else if (rawNotes is Map<String, dynamic>) {
      parsedNotes = rawNotes['instructions']?.toString();
    }

    return VendorOrderModel(
      id: (json['id'] ?? json['order_id'] ?? '') as String,
      orderNumber: json['order_number'] as String? ?? '',
      createdAt: (json['created_at'] ?? json['placed_at']) != null
          ? parseApiDateTimeToLocal(
              (json['created_at'] ?? json['placed_at']).toString(),
            )
          : DateTime.now(),
      itemsCount: _asNum(json['items_count'])?.toInt() ??
          _asNum(json['item_count'])?.toInt() ??
          rawItems.length,
      amount: _asNum(json['grand_total'])?.toDouble() ??
          _asNum(json['total_amount'])?.toDouble() ??
          _asNum(json['amount'])?.toDouble() ?? 0.0,
      status: status,
      orderType: json['type'] as String? ?? json['order_type'] as String? ?? 'INSTANT',
      eta: etaDisplay,
      isVegetarian: json['is_vegetarian'] as bool? ?? true,
      dietaryTags: rawTags,
      customerName: (json['user']?['full_name'] ??
              json['user_name'] ??
              json['customer_name'] ??
              'Customer') as String,
      specialNotes: parsedNotes,
      items: rawItems.map(VendorOrderItem.fromJson).toList().cast<VendorOrderItem>(),
      subtotal: _asNum(json['subtotal'])?.toDouble() ?? 0.0,
      taxes: _asNum(json['tax'])?.toDouble() ?? 0.0,
      deliveryFee: _asNum(json['delivery_fee'])?.toDouble() ?? 0.0,
      deliveryType: json['delivery_type'] as String? ?? 'DINE_IN',
      deliveryAddress: json['delivery_address'] as String?,
      isPriority: json['is_priority'] as bool? ?? false,
      isPreOrder: (json['type'] as String?)?.toUpperCase() == 'PRE_ORDER',
      scheduledFor: tryParseApiDateTimeToLocal(
        json['scheduled_for']?.toString(),
      ),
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
    bool? isPriority,
    bool? isPreOrder,
    DateTime? scheduledFor,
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
      isPriority: isPriority ?? this.isPriority,
      isPreOrder: isPreOrder ?? this.isPreOrder,
      scheduledFor: scheduledFor ?? this.scheduledFor,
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
