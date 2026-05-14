import '../../../core/utils/api_datetime.dart';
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

/// Reject text from order row (Prisma may expose camelCase or snake_case in JSON).
String? rejectReasonFromJsonMap(Map<String, dynamic> json) {
  final v = json['reject_reason'] ?? json['rejectReason'];
  if (v is String) {
    final t = v.trim();
    if (t.isNotEmpty) return t;
  }
  return null;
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
    case 'delivered':
    case 'collected':
    case 'picked_up':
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

int _totalUnitsFromItems(List<dynamic>? items) {
  if (items == null) return 0;
  var s = 0;
  for (final raw in items) {
    if (raw is Map) s += _asNum(raw['quantity'])?.toInt() ?? 1;
  }
  return s;
}

String? _itemsPreviewLineFromItems(List<dynamic>? items) {
  if (items == null || items.isEmpty) return null;
  final parts = <String>[];
  for (final raw in items) {
    if (raw is! Map) continue;
    final m = Map<String, dynamic>.from(raw);
    final qty = _asNum(m['quantity'])?.toInt() ?? 1;
    final menu = m['menu_item'] is Map
        ? Map<String, dynamic>.from(m['menu_item'] as Map)
        : null;
    final item =
        m['item'] is Map ? Map<String, dynamic>.from(m['item'] as Map) : null;
    String name = '';
    for (final c in [
      m['name'],
      m['item_name'],
      m['title'],
      menu?['name'],
      menu?['item_name'],
      item?['name'],
      item?['item_name'],
    ]) {
      if (c is String && c.trim().isNotEmpty) {
        name = c.trim();
        break;
      }
    }
    if (name.isEmpty) name = 'Item';
    parts.add('$qty× $name');
  }
  if (parts.isEmpty) return null;
  if (parts.length == 1) return parts.first;
  if (parts.length == 2) return parts.join(', ');
  return '${parts[0]}, ${parts[1]} + ${parts.length - 2} more';
}

class OrderSummary {
  final String orderId;
  final String orderNumber; // e.g. BHO-847291
  final String vendorName;
  final String vendorLogoUrl;
  final DateTime placedAt; // was orderTime
  final int itemCount;
  final String primaryItemName;
  final double totalAmount;
  final OrderStatus status;
  final OrderCategory category;
  final DeliveryType deliveryType;
  final String? deliveryAddress;
  final bool hasRating;
  final String? type; // INSTANT | PRE_ORDER | BULK | RECURRING
  final String? vendorProfileId;
  final String? tenantId;
  final String? itemsPreviewLine;
  /// Vendor/system reject message (e.g. auto-reject timeout).
  final String? rejectionReason;

  double get progress => _progressForStatus(status);

  OrderSummary({
    required this.orderId,
    this.orderNumber = '',
    required this.vendorName,
    this.vendorLogoUrl = '',
    required this.placedAt,
    required this.itemCount,
    this.primaryItemName = '',
    required this.totalAmount,
    required this.status,
    required this.category,
    this.deliveryType = DeliveryType.dineIn,
    this.deliveryAddress,
    this.hasRating = false,
    this.type,
    this.vendorProfileId,
    this.tenantId,
    this.itemsPreviewLine,
    this.rejectionReason,
  });

  // Keep legacy alias so existing screens don't break
  DateTime get orderTime => placedAt;

  factory OrderSummary.fromJson(Map<String, dynamic> json) {
    final status = orderStatusFromString(json['status'] as String?);
    final isActive = status == OrderStatus.placed ||
        status == OrderStatus.accepted ||
        status == OrderStatus.preparing ||
        status == OrderStatus.ready;
    final items = (json['items'] as List?) ?? const [];
    final units = _totalUnitsFromItems(items);
    final previewLine = _itemsPreviewLineFromItems(items);
    String firstItemName = '';
    if (items.isNotEmpty && items.first is Map) {
      final first = Map<String, dynamic>.from(items.first as Map);
      final menu = first['menu_item'] is Map
          ? Map<String, dynamic>.from(first['menu_item'] as Map)
          : null;
      final item = first['item'] is Map
          ? Map<String, dynamic>.from(first['item'] as Map)
          : null;
      final candidates = [
        first['name'],
        first['item_name'],
        first['title'],
        menu?['name'],
        menu?['item_name'],
        item?['name'],
        item?['item_name'],
      ];
      for (final c in candidates) {
        if (c is String && c.trim().isNotEmpty) {
          firstItemName = c.trim();
          break;
        }
      }
    }

    final hasRating = (json['has_rating'] as bool?) ??
        (json['is_rated'] as bool?) ??
        (json['rated'] as bool?) ??
        (json['rating_id'] != null) || (json['rating'] != null);

    return OrderSummary(
      orderId: json['id'] as String? ?? '',
      orderNumber: json['order_number'] as String? ?? '',
      vendorName: (json['vendor']?['business_name'] ??
          json['vendor']?['name'] ??
          json['vendor_name'] ??
          json['vendor_business_name'] ??
          '') as String,
      vendorLogoUrl: json['vendor']?['logo_url'] as String? ?? '',
      placedAt: json['placed_at'] != null
          ? parseApiDateTimeToLocal(json['placed_at'] as String)
          : DateTime.now(),
      itemCount: units > 0
          ? units
          : (_asNum(json['items_count'])?.toInt() ??
              _asNum(json['item_count'])?.toInt() ??
              items.length),
      primaryItemName: firstItemName,
      totalAmount: _asNum(json['grand_total'])?.toDouble() ??
          _asNum(json['total_amount'])?.toDouble() ??
          0.0,
      status: status,
      category: isActive ? OrderCategory.active : OrderCategory.past,
      deliveryType: deliveryTypeFromString(json['delivery_type'] as String?),
      deliveryAddress: json['delivery_address'] as String?,
      hasRating: hasRating,
      type: json['type'] as String?,
      vendorProfileId: json['vendor_id'] as String?,
      tenantId: json['tenant_id'] as String?,
      itemsPreviewLine: previewLine,
      rejectionReason: rejectReasonFromJsonMap(json),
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
  /// Server `payment_status` (PAID, PENDING, FAILED, …).
  final String paymentStatus;
  final String? notes;
  final DateTime? scheduledFor;
  final List<OrderStatusHistoryEntry> statusHistory;
  /// Vendor-promised ready time (EP-110); set when vendor accepts or updates ETA.
  final DateTime? estimatedReadyAt;
  /// Minutes until [estimatedReadyAt] from “now” when that time exists; else server `eta_minutes`.
  final int? etaMinutesRemaining;

  OrderDetail({
    required super.orderId,
    super.orderNumber,
    required super.vendorName,
    super.vendorLogoUrl,
    required super.placedAt,
    required super.itemCount,
    super.primaryItemName,
    required super.totalAmount,
    required super.status,
    required super.category,
    super.deliveryType,
    super.deliveryAddress,
    super.hasRating,
    super.type,
    super.vendorProfileId,
    super.tenantId,
    super.itemsPreviewLine,
    super.rejectionReason,
    this.items = const [],
    this.subtotal = 0.0,
    this.tax = 0.0,
    this.grandTotal = 0.0,
    this.paymentMethod = 'CASH',
    this.paymentStatus = 'PENDING',
    this.notes,
    this.scheduledFor,
    this.statusHistory = const [],
    this.estimatedReadyAt,
    this.etaMinutesRemaining,
  });

  factory OrderDetail.fromJson(Map<String, dynamic> json) {
    final base = OrderSummary.fromJson(json);
    final rawItemsList = (json['items'] as List?) ??
        (json['order_items'] as List?) ??
        (json['line_items'] as List?) ??
        const [];
    final rawItems = rawItemsList
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final rawHistory =
        (json['status_history'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final mappedItems = rawItems.map(OrderDetailItem.fromJson).toList();
    final subtotal = _asNum(json['subtotal'])?.toDouble() ??
        mappedItems.fold<double>(0, (sum, item) => sum + item.subtotal);
    final tax = _asNum(json['tax'] ?? json['tax_amount'])?.toDouble() ?? 0.0;
    final grandTotal =
        _asNum(json['grand_total'] ?? json['total_amount'])?.toDouble() ??
            (subtotal + tax);

    final paymentStatus = (json['payment_status'] ?? json['paymentStatus'] ?? 'PENDING')
        .toString()
        .toUpperCase();

    String? rejectionReason = base.rejectionReason;
    if (rejectionReason == null || rejectionReason.isEmpty) {
      for (final entry in rawHistory) {
        final toStatus = (entry['to_status'] ?? entry['status']) as String?;
        if (toStatus?.toUpperCase() == 'REJECTED') {
          final meta = entry['metadata'];
          if (meta is Map) {
            rejectionReason =
                meta['notes'] as String? ?? meta['reason'] as String?;
          }
          break;
        }
      }
    }

    final estReady =
        tryParseApiDateTimeToLocal(json['estimated_ready_at'] as String?);
    final etaSrv =
        _asNum(json['eta_mins'] ?? json['eta_minutes'])?.toInt();
    int? etaRem = etaSrv;
    if (estReady != null) {
      final diff = estReady.difference(DateTime.now());
      etaRem = diff.inMinutes < 0 ? 0 : diff.inMinutes;
    }

    return OrderDetail(
      orderId: base.orderId,
      orderNumber: base.orderNumber,
      vendorName: base.vendorName,
      vendorLogoUrl: base.vendorLogoUrl,
      placedAt: base.placedAt,
      itemCount: base.itemCount,
      primaryItemName: base.primaryItemName,
      totalAmount: base.totalAmount,
      status: base.status,
      category: base.category,
      deliveryType: base.deliveryType,
      deliveryAddress: base.deliveryAddress,
      hasRating: base.hasRating,
      type: base.type,
      vendorProfileId: base.vendorProfileId,
      tenantId: base.tenantId,
      itemsPreviewLine: base.itemsPreviewLine,
      rejectionReason: rejectionReason,
      items: mappedItems,
      subtotal: subtotal,
      tax: tax,
      grandTotal: grandTotal,
      paymentMethod: json['payment_method'] as String? ?? 'CASH',
      paymentStatus: paymentStatus,
      notes: json['notes'] is String
          ? json['notes'] as String
          : (json['notes'] is Map<String, dynamic>
              ? (json['notes']['instructions'] as String?)
              : null),
      scheduledFor:
          tryParseApiDateTimeToLocal(json['scheduled_for'] as String?),
      statusHistory: rawHistory.map(OrderStatusHistoryEntry.fromJson).toList(),
      estimatedReadyAt: estReady,
      etaMinutesRemaining: etaRem,
    );
  }
}

class OrderDetailItem {
  final String id;
  final String? menuItemId;
  final String? variantId;
  final String name;
  final int quantity;
  final double unitPrice;
  final double subtotal;
  final String? notes;
  final String? variantName;

  OrderDetailItem({
    required this.id,
    this.menuItemId,
    this.variantId,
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
    final menuItem = json['menu_item'] is Map<String, dynamic>
        ? json['menu_item'] as Map<String, dynamic>
        : null;
    final item = json['item'] is Map<String, dynamic>
        ? json['item'] as Map<String, dynamic>
        : null;
    String name = '';
    for (final c in [
      json['name'],
      json['item_name'],
      json['title'],
      menuItem?['name'],
      menuItem?['item_name'],
      item?['name'],
      item?['item_name'],
    ]) {
      if (c is String && c.trim().isNotEmpty) {
        name = c.trim();
        break;
      }
    }
    return OrderDetailItem(
      id: json['id'] as String? ?? '',
      menuItemId: json['item_id'] as String? ??
          json['menu_item_id'] as String? ??
          menuItem?['id'] as String? ??
          item?['id'] as String?,
      variantId: json['variant_id'] as String? ?? json['variantId'] as String?,
      name: name,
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
      changedAt: parseApiDateTimeToLocal(json['changed_at'] as String),
      changedBy: json['changed_by'] as String?,
    );
  }
}




