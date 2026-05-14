class VendorOrderItem {
  final String id;
  final String name;
  final int quantity;
  final double price;
  final String? variant;
  final List<String> addons;
  final String? notes;

  VendorOrderItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.price,
    this.variant,
    this.addons = const [],
    this.notes,
  });

  double get lineTotal => quantity * price;

  static num? _asNum(dynamic value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value);
    return null;
  }

  static String _firstNonEmptyString(List<dynamic> values, {String fallback = ''}) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return fallback;
  }

  factory VendorOrderItem.fromJson(Map<String, dynamic> json) {
    final rawAddons = (json['addons'] as List?) ?? const [];
    final addons = rawAddons
        .map((a) {
          if (a is String) return a;
          if (a is Map<String, dynamic>) return (a['name'] ?? '').toString();
          return '';
        })
        .where((a) => a.isNotEmpty)
        .toList();
    return VendorOrderItem(
      id: (json['id'] ?? json['order_item_id'] ?? '') as String,
      name: _firstNonEmptyString([
        json['name'],
        json['item_name'],
        json['title'],
        (json['menu_item'] is Map<String, dynamic>)
            ? (json['menu_item'] as Map<String, dynamic>)['name']
            : null,
        (json['menu_item'] is Map<String, dynamic>)
            ? (json['menu_item'] as Map<String, dynamic>)['item_name']
            : null,
      ], fallback: 'Item'),
      quantity: _asNum(json['quantity'])?.toInt() ?? 1,
      price: _asNum(json['unit_price'])?.toDouble() ??
          _asNum(json['price'])?.toDouble() ?? 0.0,
      variant: _firstNonEmptyString([
        json['variant_name'],
        (json['variant'] is Map<String, dynamic>)
            ? (json['variant'] as Map<String, dynamic>)['name']
            : null,
      ]),
      addons: addons,
      notes: (json['notes'] ?? json['instructions'] ?? json['special_instructions']) as String?,
    );
  }
}

