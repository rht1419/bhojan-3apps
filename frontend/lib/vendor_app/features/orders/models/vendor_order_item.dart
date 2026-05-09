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
      name: json['name'] as String? ?? '',
      quantity: _asNum(json['quantity'])?.toInt() ?? 1,
      price: _asNum(json['unit_price'])?.toDouble() ??
          _asNum(json['price'])?.toDouble() ?? 0.0,
      variant: json['variant_name'] as String?,
      addons: addons,
      notes: (json['notes'] ?? json['instructions'] ?? json['special_instructions']) as String?,
    );
  }
}
