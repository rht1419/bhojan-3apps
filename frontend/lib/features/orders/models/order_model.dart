import 'order_tracker_model.dart';

enum OrderCategory { active, past, upcoming }

class OrderSummary {
  final String orderId;
  final String vendorName;
  final String vendorLogoUrl;
  final DateTime orderTime;
  final int itemCount;
  final double totalAmount;
  final OrderStatus status;
  final OrderCategory category;
  final double? progress; // 0.0 to 1.0 for active orders

  OrderSummary({
    required this.orderId,
    required this.vendorName,
    required this.vendorLogoUrl,
    required this.orderTime,
    required this.itemCount,
    required this.totalAmount,
    required this.status,
    required this.category,
    this.progress,
  });
}
