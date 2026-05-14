import '../../../core/utils/api_datetime.dart';

/// Line from stored `cart_snapshot` (names optional — setup may only store menu_item_id).
class RecurringCartLine {
  final int quantity;
  final String label;
  final String? priceLabel;

  const RecurringCartLine({
    required this.quantity,
    required this.label,
    this.priceLabel,
  });
}

class RecurringOrder {
  final String id;
  final String vendorId;
  final String vendorName;
  final String frequency; // display string e.g. "Mon, Wed, Fri"
  final List<int> weekdays; // 0=Sun … 6=Sat
  final String nextRun; // display string e.g. "Today, 12:45 PM"
  final DateTime? nextOrderAt;
  final bool isActive;
  final bool isPaused;
  final int ordersGenerated;
  final String? pauseReason;
  final List<RecurringCartLine> cartLines;

  RecurringOrder({
    required this.id,
    this.vendorId = '',
    required this.vendorName,
    required this.frequency,
    this.weekdays = const [],
    required this.nextRun,
    this.nextOrderAt,
    this.isActive = true,
    this.isPaused = false,
    this.ordersGenerated = 0,
    this.pauseReason,
    this.cartLines = const [],
  });

  factory RecurringOrder.fromJson(Map<String, dynamic> json) {
    final rawDays = (json['weekdays'] ?? json['days']) as List?;
    final weekdays = rawDays == null
        ? <int>[]
        : rawDays
            .map((e) => e is int ? e : int.tryParse('$e'))
            .whereType<int>()
            .toList();
    final nextAt = tryParseApiDateTimeToLocal(json['next_order_at']?.toString());
    final vendorRaw = json['vendor'];
    final vendorName = json['vendor_name'] as String? ??
        (vendorRaw is Map ? vendorRaw['business_name'] as String? : null) ??
        '';

    return RecurringOrder(
      id: (json['id'] ?? json['recurring_order_id'] ?? '') as String,
      vendorId: (json['vendor_id'] ?? '') as String,
      vendorName: vendorName,
      frequency: json['frequency_display'] as String? ??
          _frequencyEnumLabel(json['frequency'] as String?) ??
          _buildFrequency(weekdays),
      weekdays: weekdays,
      nextRun: json['next_run_display'] as String? ?? _formatNextRun(nextAt),
      nextOrderAt: nextAt,
      isActive: json['is_active'] as bool? ?? true,
      isPaused: json['is_paused'] as bool? ?? false,
      ordersGenerated: (json['orders_generated'] as num?)?.toInt() ?? 0,
      pauseReason: json['pause_reason'] as String?,
      cartLines: _parseCartLines(json['cart_snapshot']),
    );
  }

  RecurringOrder copyWith({
    String? id,
    String? vendorId,
    String? vendorName,
    String? frequency,
    List<int>? weekdays,
    String? nextRun,
    DateTime? nextOrderAt,
    bool? isActive,
    bool? isPaused,
    int? ordersGenerated,
    String? pauseReason,
    List<RecurringCartLine>? cartLines,
  }) {
    return RecurringOrder(
      id: id ?? this.id,
      vendorId: vendorId ?? this.vendorId,
      vendorName: vendorName ?? this.vendorName,
      frequency: frequency ?? this.frequency,
      weekdays: weekdays ?? this.weekdays,
      nextRun: nextRun ?? this.nextRun,
      nextOrderAt: nextOrderAt ?? this.nextOrderAt,
      isActive: isActive ?? this.isActive,
      isPaused: isPaused ?? this.isPaused,
      ordersGenerated: ordersGenerated ?? this.ordersGenerated,
      pauseReason: pauseReason ?? this.pauseReason,
      cartLines: cartLines ?? this.cartLines,
    );
  }

  /// Local wall-clock time for recurring pickup (same clock as [nextOrderAt]).
  static String formatPickupTime(DateTime? dt) {
    if (dt == null) return '—';
    return _hm(dt);
  }

  static List<RecurringCartLine> _parseCartLines(dynamic snapshot) {
    if (snapshot is! Map) return const [];
    final items = snapshot['items'];
    if (items is! List) return const [];
    final lines = <RecurringCartLine>[];
    for (final raw in items) {
      if (raw is! Map) continue;
      final m = Map<String, dynamic>.from(raw);
      final qty = (m['quantity'] as num?)?.toInt() ?? 1;
      final label = m['name'] as String? ??
          m['menu_item_name'] as String? ??
          m['title'] as String? ??
          'Menu item';
      final price = m['unit_price'] ?? m['price'];
      String? priceLabel;
      if (price is num) {
        priceLabel = '₹${price.toStringAsFixed(2)}';
      }
      lines.add(RecurringCartLine(quantity: qty, label: label, priceLabel: priceLabel));
    }
    return lines;
  }

  static String? _frequencyEnumLabel(String? freq) {
    switch (freq) {
      case 'DAILY':
        return 'Daily';
      case 'WEEKDAYS':
        return 'Weekdays';
      case 'WEEKLY':
        return 'Weekly';
      default:
        return null;
    }
  }

  static const _dayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  static String _buildFrequency(List<int> days) {
    if (days.isEmpty) return 'Daily';
    if (days.length == 7) return 'Daily';
    return days.map((d) => _dayNames[d % 7]).join(', ');
  }

  static String _formatNextRun(DateTime? dt) {
    if (dt == null) return '—';
    final now = DateTime.now();
    final diff = dt.difference(now);
    if (diff.inDays == 0) return 'Today, ${_hm(dt)}';
    if (diff.inDays == 1) return 'Tomorrow, ${_hm(dt)}';
    return '${_dayNames[dt.weekday % 7]}, ${_hm(dt)}';
  }

  static String _hm(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour < 12 ? 'AM' : 'PM';
    return '$h:$m $ampm';
  }
}
