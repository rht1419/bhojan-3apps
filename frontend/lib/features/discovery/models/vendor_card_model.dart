/// Model for a vendor card displayed on the discovery home screen.
/// Matches EP-97 GET /tenants/:id/sites/:siteId/vendors response shape.
class VendorCardModel {
  final String vendorProfileId;
  final String businessName;
  final String? cuisine;
  final String? logoUrl;
  final String? bannerUrl;
  final double avgRating;
  final int ratingCount;
  final bool isOpen;
  final int? estimatedWaitMins;
  final bool isFeatured;
  bool isFavourited;
  final SubsidyBadge? subsidyBadge;

  VendorCardModel({
    required this.vendorProfileId,
    required this.businessName,
    this.cuisine,
    this.logoUrl,
    this.bannerUrl,
    this.avgRating = 0.0,
    this.ratingCount = 0,
    this.isOpen = true,
    this.estimatedWaitMins,
    this.isFeatured = false,
    this.isFavourited = false,
    this.subsidyBadge,
  });

  factory VendorCardModel.fromJson(Map<String, dynamic> json) {
    return VendorCardModel(
      vendorProfileId: json['vendor_profile_id'] as String? ??
          json['vendor_id'] as String? ??
          json['id'] as String? ??
          '',
      businessName: json['business_name'] as String? ?? 'Unknown Vendor',
      cuisine: json['cuisine'] as String?,
      logoUrl: json['logo_url'] as String?,
      bannerUrl: json['banner_url'] as String?,
      avgRating: _toDouble(json['avg_rating']) ?? 0.0,
      ratingCount: _toInt(json['rating_count']) ?? 0,
      isOpen: json['is_open'] as bool? ?? true,
      estimatedWaitMins: _toInt(json['estimated_wait_mins']),
      isFeatured: json['is_featured'] as bool? ?? false,
      isFavourited: json['is_favourited'] as bool? ?? false,
      subsidyBadge: json['subsidy_badge'] != null
          ? SubsidyBadge.fromJson(json['subsidy_badge'] as Map<String, dynamic>)
          : null,
    );
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      'vendor_profile_id': vendorProfileId,
      'business_name': businessName,
      'cuisine': cuisine,
      'logo_url': logoUrl,
      'banner_url': bannerUrl,
      'avg_rating': avgRating,
      'rating_count': ratingCount,
      'is_open': isOpen,
      'estimated_wait_mins': estimatedWaitMins,
      'is_featured': isFeatured,
      'is_favourited': isFavourited,
      'subsidy_badge': subsidyBadge?.toJson(),
    };
  }
}

class SubsidyBadge {
  final bool applicable;
  final double subsidyPerMeal;
  final String label;

  SubsidyBadge({
    required this.applicable,
    required this.subsidyPerMeal,
    required this.label,
  });

  factory SubsidyBadge.fromJson(Map<String, dynamic> json) {
    final perMeal = _toDouble(json['subsidy_per_meal']) ??
        _toDouble(json['amount']) ??
        0.0;
    return SubsidyBadge(
      applicable: json['applicable'] as bool? ?? false,
      subsidyPerMeal: perMeal,
      label: json['label'] as String? ?? '',
    );
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      'applicable': applicable,
      'subsidy_per_meal': subsidyPerMeal,
      'label': label,
    };
  }
}
