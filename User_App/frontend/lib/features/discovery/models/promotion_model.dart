/// Model for a promotional banner.
/// Matches EP-55 GET /discovery/promotions response shape.
class PromotionModel {
  final String id;
  final String title;
  final String imageUrl;
  final String? ctaText;
  final String? targetType;
  final String? targetId;
  final String? vendorId;
  final String? vendorName;

  PromotionModel({
    required this.id,
    required this.title,
    required this.imageUrl,
    this.ctaText,
    this.targetType,
    this.targetId,
    this.vendorId,
    this.vendorName,
  });

  factory PromotionModel.fromJson(Map<String, dynamic> json) {
    return PromotionModel(
      id: json['id'] as String,
      title: json['title'] as String,
      imageUrl: json['image_url'] as String,
      ctaText: json['cta_text'] as String?,
      targetType: json['target_type'] as String?,
      targetId: json['target_id'] as String?,
      vendorId: json['vendor_id'] as String?,
      vendorName: json['vendor_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'image_url': imageUrl,
      'cta_text': ctaText,
      'target_type': targetType,
      'target_id': targetId,
      'vendor_id': vendorId,
      'vendor_name': vendorName,
    };
  }
}
