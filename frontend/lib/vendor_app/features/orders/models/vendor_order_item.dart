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

  double get lineTotal {
    // Mock simple logic: ignore addon prices for now, just qty * price
    return quantity * price;
  }
}
