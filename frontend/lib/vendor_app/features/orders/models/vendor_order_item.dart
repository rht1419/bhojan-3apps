class VendorOrderItem {
  final String id;
  final String name;
  final int quantity;
  final double price;
  final String? variant;
  final List<String> addons;

  VendorOrderItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.price,
    this.variant,
    this.addons = const [],
  });

  double get lineTotal => quantity * price;

  factory VendorOrderItem.fromJson(Map<String, dynamic> json) {
    final rawAddons = (json['addons'] as List?)?.cast<String>() ?? [];
    return VendorOrderItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      price: (json['unit_price'] as num?)?.toDouble() ??
          (json['price'] as num?)?.toDouble() ?? 0.0,
      variant: json['variant_name'] as String?,
      addons: rawAddons,
    );
  }
}
