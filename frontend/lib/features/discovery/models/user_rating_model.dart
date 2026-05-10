import 'package:bhojan_frontend/core/utils/api_datetime.dart';

class UserRatingModel {
  final String ratingId;
  final String orderId;
  final String vendorName;
  final int rating;
  final String? review;
  final DateTime createdAt;

  const UserRatingModel({
    required this.ratingId,
    required this.orderId,
    required this.vendorName,
    required this.rating,
    this.review,
    required this.createdAt,
  });

  factory UserRatingModel.fromJson(Map<String, dynamic> json) {
    final order = json['order'] is Map<String, dynamic>
        ? json['order'] as Map<String, dynamic>
        : null;
    final vendor = json['vendor'] is Map<String, dynamic>
        ? json['vendor'] as Map<String, dynamic>
        : null;
    final orderVendor = order?['vendor'];
    final vendorFromOrder = orderVendor is Map<String, dynamic>
        ? orderVendor
        : null;
    String vendorName = '';
    for (final v in [
      json['vendor_name'],
      vendor?['business_name'],
      vendor?['name'],
      vendorFromOrder?['business_name'],
      vendorFromOrder?['name'],
    ]) {
      if (v is String && v.trim().isNotEmpty) {
        vendorName = v.trim();
        break;
      }
    }

    return UserRatingModel(
      ratingId: (json['rating_id'] ?? json['id'] ?? '') as String,
      orderId: (json['order_id'] ?? order?['id'] ?? '') as String,
      vendorName: vendorName,
      rating: (json['rating'] is num)
          ? (json['rating'] as num).round()
          : int.tryParse('${json['rating']}') ?? 0,
      review: json['review'] as String?,
      createdAt: tryParseApiDateTimeToLocal(json['created_at']?.toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
