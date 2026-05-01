/// Models for the Vendor Menu Screen (U-20).
/// Matches EP-53 GET /discovery/menu response shape.

class VendorMenuModel {
  final String vendorId;
  final String businessName;
  final String? bannerUrl;
  final String? logoUrl;
  final String? cuisine;
  final double avgRating;
  final int ratingCount;
  final bool isOpen;
  final String? closingTime;
  final double? subsidyPerMeal;
  final List<MenuCategoryModel> categories;

  VendorMenuModel({
    required this.vendorId,
    required this.businessName,
    this.bannerUrl,
    this.logoUrl,
    this.cuisine,
    this.avgRating = 0.0,
    this.ratingCount = 0,
    this.isOpen = true,
    this.closingTime,
    this.subsidyPerMeal,
    this.categories = const [],
  });

  factory VendorMenuModel.fromJson(Map<String, dynamic> json) {
    return VendorMenuModel(
      vendorId:       json['vendor_id'] as String,
      businessName:   json['business_name'] as String,
      bannerUrl:      json['banner_url'] as String?,
      logoUrl:        json['logo_url'] as String?,
      cuisine:        json['cuisine'] as String?,
      avgRating:      (json['avg_rating'] as num?)?.toDouble() ?? 0.0,
      ratingCount:    json['rating_count'] as int? ?? 0,
      isOpen:         json['is_open'] as bool? ?? true,
      closingTime:    json['closing_time'] as String?,
      subsidyPerMeal: (json['subsidy_per_meal'] as num?)?.toDouble(),
      categories: (json['categories'] as List<dynamic>?)
              ?.map((c) => MenuCategoryModel.fromJson(c as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class MenuCategoryModel {
  final String id;
  final String name;
  final int displayOrder;
  final List<MenuItemModel> items;

  MenuCategoryModel({
    required this.id,
    required this.name,
    this.displayOrder = 0,
    this.items = const [],
  });

  factory MenuCategoryModel.fromJson(Map<String, dynamic> json) {
    return MenuCategoryModel(
      id:           json['id'] as String,
      name:         json['name'] as String,
      displayOrder: json['display_order'] as int? ?? 0,
      items: (json['items'] as List<dynamic>?)
              ?.map((i) => MenuItemModel.fromJson(i as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class MenuItemModel {
  final String id;
  final String name;
  final String? description;
  final double basePrice;
  final String foodType; // VEG | NON_VEG | VEGAN | JAIN
  final String? imageUrl;
  bool isAvailable;
  final bool isActive;
  final ItemAttributes? attributes;
  final List<ItemVariantModel> variants;
  final List<ItemAddonModel> addons;

  MenuItemModel({
    required this.id,
    required this.name,
    this.description,
    required this.basePrice,
    this.foodType = 'VEG',
    this.imageUrl,
    this.isAvailable = true,
    this.isActive = true,
    this.attributes,
    this.variants = const [],
    this.addons = const [],
  });

  bool get hasVariants => variants.isNotEmpty;

  factory MenuItemModel.fromJson(Map<String, dynamic> json) {
    return MenuItemModel(
      id:          json['id'] as String,
      name:        json['name'] as String,
      description: json['description'] as String?,
      basePrice:   (json['base_price'] as num).toDouble(),
      foodType:    json['food_type'] as String? ?? 'VEG',
      imageUrl:    json['image_url'] as String?,
      isAvailable: json['is_available'] as bool? ?? true,
      isActive:    json['is_active'] as bool? ?? true,
      attributes:  json['attributes'] != null
          ? ItemAttributes.fromJson(json['attributes'] as Map<String, dynamic>)
          : null,
      variants: (json['variants'] as List<dynamic>?)
              ?.map((v) => ItemVariantModel.fromJson(v as Map<String, dynamic>))
              .toList() ??
          [],
      addons: (json['addons'] as List<dynamic>?)
              ?.map((a) => ItemAddonModel.fromJson(a as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class ItemAttributes {
  final int? caloriesKcal;
  final int? proteinG;
  final bool? isHealthy;
  final int? spiceLevel; // 0-3

  ItemAttributes({
    this.caloriesKcal,
    this.proteinG,
    this.isHealthy,
    this.spiceLevel,
  });

  factory ItemAttributes.fromJson(Map<String, dynamic> json) {
    return ItemAttributes(
      caloriesKcal: json['calories_kcal'] as int?,
      proteinG:     json['protein_g'] as int?,
      isHealthy:    json['is_healthy'] as bool?,
      spiceLevel:   json['spice_level'] as int?,
    );
  }
}

class ItemVariantModel {
  final String id;
  final String name;
  final double priceAdjustment;

  ItemVariantModel({
    required this.id,
    required this.name,
    this.priceAdjustment = 0,
  });

  factory ItemVariantModel.fromJson(Map<String, dynamic> json) {
    return ItemVariantModel(
      id:              json['id'] as String,
      name:            json['name'] as String,
      priceAdjustment: (json['price_adjustment'] as num?)?.toDouble() ?? 0,
    );
  }
}

class ItemAddonModel {
  final String id;
  final String name;
  final double price;

  ItemAddonModel({
    required this.id,
    required this.name,
    required this.price,
  });

  factory ItemAddonModel.fromJson(Map<String, dynamic> json) {
    return ItemAddonModel(
      id:    json['id'] as String,
      name:  json['name'] as String,
      price: (json['price'] as num).toDouble(),
    );
  }
}
