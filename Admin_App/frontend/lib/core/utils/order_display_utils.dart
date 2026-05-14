import 'package:intl/intl.dart';

import 'package:admin_app/models/order_model.dart' show DeliveryType;

/// Short customer-facing order ref.
/// Examples: `BHJ-20260506-0042` → `#0042`, `ORD-1778480201656-217` → `#217`,
/// `VIRSLBD4243162` → `#4243162` (numeric tail).
/// Replaces long order refs in stored push copy with the same short ref as [shortOrderDisplay].
String sanitizeNotificationOrderIds(String text) {
  final withoutUuids = text.replaceAllMapped(
    RegExp(
      r'#?[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
    ),
    (m) => shortOrderDisplay(null, orderId: m.group(0)!.replaceFirst('#', '')),
  );
  return withoutUuids.replaceAllMapped(
    RegExp(r'#?\b[A-Z]{2,}-[A-Za-z0-9-]*\d[A-Za-z0-9-]*\b'),
    (m) => shortOrderDisplay(m.group(0)!.replaceFirst('#', '')),
  );
}

String shortOrderDisplay(String? orderNumber, {String? orderId}) {
  final raw = (orderNumber != null && orderNumber.trim().isNotEmpty)
      ? orderNumber.trim()
      : (orderId?.trim() ?? '');
  if (raw.isEmpty) return '—';
  final parts = raw.split('-');
  if (parts.length >= 2) {
    final tail = parts.last.trim();
    if (tail.isNotEmpty && tail.length <= 12) return '#$tail';
  }
  final digitTail = RegExp(r'(\d{4,})$').firstMatch(raw);
  if (digitTail != null) return '#${digitTail.group(1)}';
  if (raw.length > 10) return '#${raw.substring(raw.length - 6)}';
  return '#$raw';
}

String _ordinalSuffix(int day) {
  if (day >= 11 && day <= 13) return 'th';
  switch (day % 10) {
    case 1:
      return 'st';
    case 2:
      return 'nd';
    case 3:
      return 'rd';
    default:
      return 'th';
  }
}

/// e.g. `29th Apr'26, 8:25 am` (reference-style bill timestamp).
String formatBillTimestamp(DateTime d) {
  final day = d.day;
  final ord = _ordinalSuffix(day);
  final month = DateFormat('MMM').format(d);
  final yy = DateFormat('yy').format(d);
  final time = DateFormat('h:mm a').format(d);
  return "$day$ord $month'$yy, $time";
}

String deliveryTypeDisplayLabel(DeliveryType type) {
  switch (type) {
    case DeliveryType.dineIn:
      return 'Dine in';
    case DeliveryType.takeaway:
      return 'Takeaway';
    case DeliveryType.deskDelivery:
      return 'Desk delivery';
  }
}

String paymentMethodDisplayLabel(String raw) {
  final r = raw.trim();
  if (r.isEmpty) return '—';
  switch (r.toUpperCase()) {
    case 'CASH':
      return 'Cash';
    case 'UPI':
      return 'UPI';
    case 'WALLET':
      return 'Wallet';
    case 'POSTPAID':
      return 'Postpaid';
    case 'SPLIT':
      return 'Split payment';
    default:
      return raw.replaceAll('_', ' ').toLowerCase().split(' ').map((w) {
        if (w.isEmpty) return w;
        return '${w[0].toUpperCase()}${w.substring(1)}';
      }).join(' ');
  }
}




