// ── Admin Discovery Models ──────────────────────────────────────────
// Covers screens A-13 → A-20

/// A-13: Site (Floor/Location) within a tenant campus
class TenantSite {
  final String id;
  final String tenantId;
  final String name;
  final String? city;
  final String? building;
  final String? floor;
  final String? address;
  final int displayOrder;
  final bool isActive;
  final int vendorCount;

  TenantSite({
    required this.id,
    required this.tenantId,
    required this.name,
    this.city,
    this.building,
    this.floor,
    this.address,
    this.displayOrder = 0,
    this.isActive = true,
    this.vendorCount = 0,
  });

  factory TenantSite.fromJson(Map<String, dynamic> json) {
    return TenantSite(
      id: json['id']?.toString() ?? '',
      tenantId: json['tenant_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      city: json['city'] as String?,
      building: json['building'] as String?,
      floor: json['floor'] as String?,
      address: json['address'] as String?,
      displayOrder: (json['display_order'] as num?)?.toInt() ?? 0,
      isActive: json['is_active'] as bool? ?? true,
      vendorCount: (json['vendor_count'] as num?)?.toInt() ?? 0,
    );
  }

  String get locationLabel {
    final parts = <String>[];
    if (building != null && building!.isNotEmpty) parts.add(building!);
    if (floor != null && floor!.isNotEmpty) parts.add(floor!);
    return parts.isEmpty ? name : '$name (${parts.join(' - ')})';
  }
}

class CreateSiteDto {
  final String name;
  final String? city;
  final String? building;
  final String? floor;
  final String? address;
  final int displayOrder;

  CreateSiteDto({
    required this.name,
    this.city,
    this.building,
    this.floor,
    this.address,
    this.displayOrder = 0,
  });

  Map<String, dynamic> toJson() => {
    'name': name,
    if (city != null) 'city': city,
    if (building != null) 'building': building,
    if (floor != null) 'floor': floor,
    if (address != null) 'address': address,
    'display_order': displayOrder,
  };
}

/// A-14: Tenant-Vendor Mapping (assignment)
class TenantVendorMapping {
  final String id;
  final String tenantId;
  final String vendorProfileId;
  final String? siteId;
  final String businessName;
  final String? logoUrl;
  final String? siteName;
  final bool isFeatured;
  final bool isVisible;
  final int displayOrder;
  final bool isSuspended;
  final bool isActivePlatform;
  final String? userId;

  TenantVendorMapping({
    required this.id,
    required this.tenantId,
    required this.vendorProfileId,
    this.siteId,
    required this.businessName,
    this.logoUrl,
    this.siteName,
    this.isFeatured = false,
    this.isVisible = true,
    this.displayOrder = 0,
    this.isSuspended = false,
    this.isActivePlatform = true,
    this.userId,
  });

  factory TenantVendorMapping.fromJson(Map<String, dynamic> json) {
    return TenantVendorMapping(
      id: json['mapping_id']?.toString() ?? json['id']?.toString() ?? '',
      tenantId: json['tenant_id']?.toString() ?? '',
      vendorProfileId: json['vendor_profile_id']?.toString() ??
          json['vendor_id']?.toString() ??
          '',
      siteId: json['site_id'] as String?,
      businessName: json['business_name']?.toString() ?? json['vendor_name']?.toString() ?? '',
      logoUrl: json['logo_url'] as String?,
      siteName: json['site_name'] as String?,
      isFeatured: json['is_featured'] as bool? ?? false,
      isVisible: json['is_visible'] as bool? ?? true,
      displayOrder: (json['display_order'] as num?)?.toInt() ?? 0,
      isSuspended: json['is_suspended'] as bool? ?? false,
      isActivePlatform: json['is_active_platform'] as bool? ?? true,
      userId: json['user_id'] as String?,
    );
  }
}

/// A-15: Discovery Config
class DiscoveryConfig {
  final bool discoveryEnabled;
  final int subsidyPerMeal;
  final String subsidyType; // 'FLAT' | 'PERCENTAGE'
  final List<OrderingWindow> orderingWindows;
  final List<String> allowedMealTypes;

  DiscoveryConfig({
    this.discoveryEnabled = true,
    this.subsidyPerMeal = 0,
    this.subsidyType = 'FLAT',
    this.orderingWindows = const [],
    this.allowedMealTypes = const [],
  });

  factory DiscoveryConfig.fromJson(Map<String, dynamic> json) {
    return DiscoveryConfig(
      discoveryEnabled: json['discovery_enabled'] as bool? ?? true,
      subsidyPerMeal: _toInt(json['subsidy_per_meal']),
      subsidyType: json['subsidy_type']?.toString() ?? 'FLAT',
      orderingWindows: (json['ordering_windows'] as List? ?? [])
          .map((w) => OrderingWindow.fromJson(w as Map<String, dynamic>))
          .toList(),
      allowedMealTypes: (json['allowed_meal_types'] as List? ?? [])
          .map((m) => m.toString())
          .toList(),
    );
  }

  /// EP-36 `GET /tenants/:id/settings` — maps JSON fields to this model.
  factory DiscoveryConfig.fromTenantSettings(Map<String, dynamic> json) {
    final ow = json['ordering_windows'];
    List<OrderingWindow> windows = [];
    if (ow is List) {
      windows = ow.map((e) {
        if (e is Map<String, dynamic>) {
          return OrderingWindow(
            mealType: e['meal_type']?.toString() ??
                e['slot']?.toString() ??
                'LUNCH',
            fromTime: e['from_time']?.toString() ??
                e['from']?.toString() ??
                '11:00',
            toTime:
                e['to_time']?.toString() ?? e['to']?.toString() ?? '14:00',
          );
        }
        return OrderingWindow(mealType: 'LUNCH', fromTime: '11:00', toTime: '14:00');
      }).toList();
    }
    final meals = json['allowed_meal_types'];
    return DiscoveryConfig(
      discoveryEnabled: json['is_discovery_enabled'] as bool? ?? true,
      subsidyPerMeal: _toInt(json['subsidy_per_meal']),
      subsidyType: json['subsidy_type']?.toString() ?? 'FLAT',
      orderingWindows: windows,
      allowedMealTypes: meals is List ? meals.map((m) => m.toString()).toList() : const [],
    );
  }

  static int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    if (v is String) return double.tryParse(v)?.toInt() ?? 0;
    return 0;
  }

  Map<String, dynamic> toJson() => {
    'discovery_enabled': discoveryEnabled,
    'subsidy_per_meal': subsidyPerMeal,
    'subsidy_type': subsidyType,
    'ordering_windows': orderingWindows.map((w) => w.toJson()).toList(),
    'allowed_meal_types': allowedMealTypes,
  };
}

class OrderingWindow {
  final String mealType;
  final String fromTime;
  final String toTime;

  OrderingWindow({
    required this.mealType,
    required this.fromTime,
    required this.toTime,
  });

  factory OrderingWindow.fromJson(Map<String, dynamic> json) {
    return OrderingWindow(
      mealType: json['meal_type']?.toString() ?? '',
      fromTime: json['from_time']?.toString() ?? '',
      toTime: json['to_time']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'meal_type': mealType,
    'from_time': fromTime,
    'to_time': toTime,
  };
}

/// A-16: Menu Curation
class MenuCurationItem {
  final String id;
  final String menuItemId;
  final String itemName;
  final double price;
  final String? foodType; // VEG, NON_VEG, VEGAN
  final String vendorName;
  final bool isVisible;
  final bool forceOos;
  final int? maxQtyPerItem;

  MenuCurationItem({
    required this.id,
    required this.menuItemId,
    required this.itemName,
    required this.price,
    this.foodType,
    required this.vendorName,
    this.isVisible = true,
    this.forceOos = false,
    this.maxQtyPerItem,
  });

  factory MenuCurationItem.fromJson(Map<String, dynamic> json) {
    return MenuCurationItem(
      id: json['id']?.toString() ?? '',
      menuItemId: json['menu_item_id']?.toString() ?? '',
      itemName: json['item_name']?.toString() ?? json['name']?.toString() ?? '',
      price: _toDouble(json['price']),
      foodType: json['food_type'] as String?,
      vendorName: json['vendor_name']?.toString() ?? '',
      isVisible: json['is_visible'] as bool? ?? true,
      forceOos: json['force_oos'] as bool? ?? false,
      maxQtyPerItem: _toInt(json['max_qty_per_item'] ?? json['max_qty']),
    );
  }

  static int? _toInt(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toInt();
    if (v is String) return double.tryParse(v)?.toInt();
    return null;
  }

  static double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0.0;
    return 0.0;
  }
}


/// A-18: Promotion
class AdminPromotion {
  final String id;
  final String title;
  final String? bannerImageUrl;
  final String? ctaText;
  final String? targetType; // 'VENDOR' | 'CATEGORY' | 'MENU_ITEM'
  final String? targetId;
  final String? siteId;
  final String? siteName;
  final DateTime? startAt;
  final DateTime? endAt;
  final int displayOrder;
  final bool isActive;
  final int clickCount;

  AdminPromotion({
    required this.id,
    required this.title,
    this.bannerImageUrl,
    this.ctaText,
    this.targetType,
    this.targetId,
    this.siteId,
    this.siteName,
    this.startAt,
    this.endAt,
    this.displayOrder = 0,
    this.isActive = true,
    this.clickCount = 0,
  });

  factory AdminPromotion.fromJson(Map<String, dynamic> json) {
    return AdminPromotion(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      bannerImageUrl: json['banner_image_url'] as String? ??
          json['image_url'] as String?,
      ctaText: json['cta_text'] as String?,
      targetType: json['target_type'] as String?,
      targetId: json['target_id'] as String?,
      siteId: json['site_id'] as String?,
      siteName: json['site_name'] as String?,
      startAt: json['start_at'] != null ? DateTime.tryParse(json['start_at'].toString()) : null,
      endAt: json['end_at'] != null ? DateTime.tryParse(json['end_at'].toString()) : null,
      displayOrder: (json['display_order'] as num?)?.toInt() ?? 0,
      isActive: json['is_active'] as bool? ?? true,
      clickCount: (json['click_count'] as num?)?.toInt() ??
          (json['event_count'] as num?)?.toInt() ??
          0,
    );
  }

  String get statusLabel {
    if (!isActive) return 'Inactive';
    final now = DateTime.now();
    if (startAt != null && startAt!.isAfter(now)) return 'Scheduled';
    if (endAt != null && endAt!.isBefore(now)) return 'Expired';
    if (isActive && startAt != null && endAt != null && !startAt!.isAfter(now) && !endAt!.isBefore(now)) return 'Live';
    return 'Active';
  }
}

/// A-19: Review for moderation
class AdminReview {
  final String id;
  final String vendorName;
  final String? userName;
  final int rating;
  final String? reviewText;
  final DateTime? createdAt;
  final bool isHidden;
  final String? hideReason;
  final int flagCount;

  AdminReview({
    required this.id,
    required this.vendorName,
    this.userName,
    required this.rating,
    this.reviewText,
    this.createdAt,
    this.isHidden = false,
    this.hideReason,
    this.flagCount = 0,
  });

  factory AdminReview.fromJson(Map<String, dynamic> json) {
    return AdminReview(
      id: json['id']?.toString() ?? '',
      vendorName: json['vendor_name']?.toString() ?? '',
      userName: json['user_name'] as String?,
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      reviewText: json['review_text'] as String?,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      isHidden: json['is_hidden'] as bool? ?? false,
      hideReason: json['hide_reason'] as String?,
      flagCount: (json['flag_count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Row from `GET /admin/discovery/ratings/flags`.
  factory AdminReview.fromFlagRow(Map<String, dynamic> json) {
    return AdminReview(
      id: json['rating_id']?.toString() ?? '',
      vendorName: json['vendor_name']?.toString() ?? '',
      userName: json['flagged_by']?.toString(),
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      reviewText: json['review']?.toString(),
      createdAt: json['flagged_at'] != null
          ? DateTime.tryParse(json['flagged_at'].toString())
          : null,
      isHidden: false,
      hideReason: json['reason']?.toString(),
      flagCount: 1,
    );
  }
}

/// A-20: Discovery Analytics
class DiscoveryAnalytics {
  final int totalFavourites;
  final int promotionClicks;
  final double avgRating;
  final String topSearchTerm;
  final List<VendorPopularity> vendorPopularity;
  final List<DailyClicks> dailyClicks;
  final Map<int, int> ratingDistribution;

  DiscoveryAnalytics({
    this.totalFavourites = 0,
    this.promotionClicks = 0,
    this.avgRating = 0,
    this.topSearchTerm = '',
    this.vendorPopularity = const [],
    this.dailyClicks = const [],
    this.ratingDistribution = const {},
  });

  factory DiscoveryAnalytics.fromJson(Map<String, dynamic> json) {
    return DiscoveryAnalytics(
      totalFavourites: json['total_favourites'] as int? ?? 0,
      promotionClicks: json['promotion_clicks'] as int? ?? 0,
      avgRating: (json['avg_rating'] as num?)?.toDouble() ?? 0,
      topSearchTerm: json['top_search_term']?.toString() ?? '',
      vendorPopularity: (json['vendor_popularity'] as List? ?? [])
          .map((v) => VendorPopularity.fromJson(v as Map<String, dynamic>))
          .toList(),
      dailyClicks: (json['daily_clicks'] as List? ?? [])
          .map((d) => DailyClicks.fromJson(d as Map<String, dynamic>))
          .toList(),
      ratingDistribution: (json['rating_distribution'] as Map? ?? {})
          .map((k, v) => MapEntry(int.parse(k.toString()), v as int)),
    );
  }

  /// EP-93 aggregate payload from `GET /admin/discovery/analytics`.
  factory DiscoveryAnalytics.fromBackendMap(Map<String, dynamic> json) {
    final top = json['top_vendors'] as List? ?? [];
    final popularity = top.map((v) {
      final m = v as Map<String, dynamic>;
      return VendorPopularity(
        vendorName: m['business_name']?.toString() ?? '',
        favouriteCount: (m['order_count'] as num?)?.toInt() ?? 0,
      );
    }).toList();

    return DiscoveryAnalytics(
      totalFavourites: (json['favourites_added'] as num?)?.toInt() ?? 0,
      promotionClicks: (json['promotion_clicks'] as num?)?.toInt() ?? 0,
      avgRating: 0,
      topSearchTerm: '',
      vendorPopularity: popularity,
      dailyClicks: const [],
      ratingDistribution: const {},
    );
  }
}

class VendorPopularity {
  final String vendorName;
  final int favouriteCount;

  VendorPopularity({required this.vendorName, required this.favouriteCount});

  factory VendorPopularity.fromJson(Map<String, dynamic> json) {
    return VendorPopularity(
      vendorName: json['vendor_name']?.toString() ?? '',
      favouriteCount: json['favourite_count'] as int? ?? 0,
    );
  }
}

class DailyClicks {
  final String date;
  final int clicks;

  DailyClicks({required this.date, required this.clicks});

  factory DailyClicks.fromJson(Map<String, dynamic> json) {
    return DailyClicks(
      date: json['date']?.toString() ?? '',
      clicks: json['clicks'] as int? ?? 0,
    );
  }
}
