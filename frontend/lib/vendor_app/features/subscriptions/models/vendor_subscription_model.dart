import 'package:bhojan_frontend/core/utils/api_datetime.dart';

enum SubscriptionStatus { active, paused, expired }

/// Maps `/vendor/subscriptions` recurring order rows (EP-138).
class VendorSubscriptionModel {
  final String id;
  final String userAlias;
  final String frequency; // 'Daily', 'Weekly', 'Weekdays'
  final DateTime nextRun;
  final SubscriptionStatus status;
  final List<String> items;
  final double dailyAmount;
  final String? pauseReason;

  VendorSubscriptionModel({
    required this.id,
    required this.userAlias,
    required this.frequency,
    required this.nextRun,
    required this.status,
    required this.items,
    required this.dailyAmount,
    this.pauseReason,
  });

  factory VendorSubscriptionModel.fromApiJson(Map<String, dynamic> json) {
    final user = json['user'];
    String alias = 'Customer';
    if (user is Map<String, dynamic>) {
      final name = user['full_name'] as String?;
      final email = user['email'] as String?;
      if (name != null && name.trim().isNotEmpty) {
        alias = name.trim();
      } else if (email != null && email.isNotEmpty) {
        alias = email;
      }
    }

    final freq = json['frequency'] as String? ?? 'DAILY';
    String frequencyLabel;
    switch (freq) {
      case 'WEEKDAYS':
        frequencyLabel = 'Weekdays';
        break;
      case 'WEEKLY':
        frequencyLabel = 'Weekly';
        break;
      default:
        frequencyLabel = 'Daily';
    }

    final pauses = json['pauses'] as List<dynamic>? ?? [];
    final paused = pauses.isNotEmpty;
    String? pauseReason;
    if (paused && pauses.first is Map<String, dynamic>) {
      pauseReason =
          (pauses.first as Map<String, dynamic>)['reason'] as String?;
    }

    final nextRaw = json['next_order_at'];
    DateTime nextRun;
    if (nextRaw != null) {
      nextRun = tryParseApiDateTimeToLocal(nextRaw.toString()) ??
          DateTime.now().add(const Duration(days: 1));
    } else {
      nextRun = DateTime.now().add(const Duration(days: 1));
    }

    final cart = json['cart_snapshot'];
    final items = _labelsFromCartSnapshot(cart);
    final amount = _amountFromCartSnapshot(cart);

    final activeFlag = json['is_active'] as bool? ?? true;
    final status = (!activeFlag || paused)
        ? SubscriptionStatus.paused
        : SubscriptionStatus.active;

    return VendorSubscriptionModel(
      id: json['id'] as String,
      userAlias: alias,
      frequency: frequencyLabel,
      nextRun: nextRun,
      status: status,
      items: items,
      dailyAmount: amount,
      pauseReason: pauseReason,
    );
  }

  static List<String> _labelsFromCartSnapshot(dynamic cart) {
    if (cart is! Map<String, dynamic>) return ['Items'];
    final raw = cart['items'];
    if (raw is! List || raw.isEmpty) return ['Items'];
    return raw.map((e) {
      if (e is! Map<String, dynamic>) return 'Item';
      final name = e['name'] as String? ??
          e['title'] as String? ??
          e['menu_item_name'] as String?;
      if (name != null && name.isNotEmpty) return name;
      final qty = e['quantity'];
      final q = qty is num ? qty.toInt() : 1;
      return 'Menu item × $q';
    }).toList();
  }

  static double _amountFromCartSnapshot(dynamic cart) {
    if (cart is! Map<String, dynamic>) return 0;
    final raw = cart['items'];
    if (raw is! List) return 0;
    double sum = 0;
    for (final e in raw) {
      if (e is! Map<String, dynamic>) continue;
      final sub = e['subtotal'];
      if (sub is num) {
        sum += sub.toDouble();
        continue;
      }
      final unit = e['unit_price'];
      final qty = e['quantity'];
      if (unit is num && qty is num) {
        sum += unit.toDouble() * qty.toDouble();
      }
    }
    return sum;
  }

  VendorSubscriptionModel copyWith({
    String? id,
    String? userAlias,
    String? frequency,
    DateTime? nextRun,
    SubscriptionStatus? status,
    List<String>? items,
    double? dailyAmount,
    String? pauseReason,
  }) {
    return VendorSubscriptionModel(
      id: id ?? this.id,
      userAlias: userAlias ?? this.userAlias,
      frequency: frequency ?? this.frequency,
      nextRun: nextRun ?? this.nextRun,
      status: status ?? this.status,
      items: items ?? this.items,
      dailyAmount: dailyAmount ?? this.dailyAmount,
      pauseReason: pauseReason ?? this.pauseReason,
    );
  }
}
