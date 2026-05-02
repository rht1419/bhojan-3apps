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
    return UserRatingModel(
      ratingId: json['rating_id'] as String? ?? '',
      orderId: json['order_id'] as String? ?? '',
      vendorName: json['vendor_name'] as String? ?? '',
      rating: json['rating'] as int? ?? 0,
      review: json['review'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
