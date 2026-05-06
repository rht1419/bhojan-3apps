enum OrderStatus {
  placed,
  accepted,
  preparing,
  ready,
  completed,
  cancelled
}

class OrderTrackerState {
  final String orderId;
  final OrderStatus currentStatus;
  final String vendorName;
  final List<OrderItem> items;
  final DateTime estimatedReadyTime;
  final Map<OrderStatus, DateTime> timeline;

  OrderTrackerState({
    required this.orderId,
    required this.currentStatus,
    required this.vendorName,
    required this.items,
    required this.estimatedReadyTime,
    required this.timeline,
  });

  double get subtotal => items.fold(0, (sum, item) => sum + item.totalPrice);
  double get tax => subtotal * 0.05;
  double get platformFee => 2.99;
  double get grandTotal => subtotal + tax + platformFee;

  OrderTrackerState copyWith({
    String? orderId,
    OrderStatus? currentStatus,
    String? vendorName,
    List<OrderItem>? items,
    DateTime? estimatedReadyTime,
    Map<OrderStatus, DateTime>? timeline,
  }) {
    return OrderTrackerState(
      orderId: orderId ?? this.orderId,
      currentStatus: currentStatus ?? this.currentStatus,
      vendorName: vendorName ?? this.vendorName,
      items: items ?? this.items,
      estimatedReadyTime: estimatedReadyTime ?? this.estimatedReadyTime,
      timeline: timeline ?? this.timeline,
    );
  }
}

class OrderItem {
  final String id;
  final String name;
  final int quantity;
  final double unitPrice;
  final String? instructions;

  OrderItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.instructions,
  });

  double get totalPrice => unitPrice * quantity;

  OrderItem copyWith({
    String? id,
    String? name,
    int? quantity,
    double? unitPrice,
    String? instructions,
  }) {
    return OrderItem(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      unitPrice: unitPrice ?? this.unitPrice,
      instructions: instructions ?? this.instructions,
    );
  }
}
