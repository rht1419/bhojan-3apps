// Models for the Vendor Menu Screen (U-20).
// EP-51 GET /discovery/menu returns a category array; EP-53 is item detail.

class VendorMenuModel {
  final String vendorId;
  final String businessName;
  final String? bannerUrl;
  final String? logoUrl;
  final String? cuisine;
  final double avgRating;
  final int ratingCount;
  final bool isOpen;
  final bool acceptsOrders;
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
    this.acceptsOrders = true,
    this.closingTime,
    this.subsidyPerMeal,
    this.categories = const [],
  });

  VendorMenuModel copyWith({
    String? vendorId,
    String? businessName,
    String? bannerUrl,
    String? logoUrl,
    String? cuisine,
    double? avgRating,
    int? ratingCount,
    bool? isOpen,
    bool? acceptsOrders,
    String? closingTime,
    double? subsidyPerMeal,
    List<MenuCategoryModel>? categories,
  }) {
    return VendorMenuModel(
      vendorId: vendorId ?? this.vendorId,
      businessName: businessName ?? this.businessName,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      logoUrl: logoUrl ?? this.logoUrl,
      cuisine: cuisine ?? this.cuisine,
      avgRating: avgRating ?? this.avgRating,
      ratingCount: ratingCount ?? this.ratingCount,
      isOpen: isOpen ?? this.isOpen,
      acceptsOrders: acceptsOrders ?? this.acceptsOrders,
      closingTime: closingTime ?? this.closingTime,
      subsidyPerMeal: subsidyPerMeal ?? this.subsidyPerMeal,
      categories: categories ?? this.categories,
    );
  }

  factory VendorMenuModel.fromJson(Map<String, dynamic> json) {
    return VendorMenuModel(
      vendorId:
          json['vendor_profile_id'] as String? ?? json['vendor_id'] as String,
      businessName: json['business_name'] as String,
      bannerUrl: json['banner_url'] as String?,
      logoUrl: json['logo_url'] as String?,
      cuisine: json['cuisine'] as String?,
      avgRating: num.tryParse(json['avg_rating']?.toString() ?? '')?.toDouble() ?? 0.0,
      ratingCount: num.tryParse(json['rating_count']?.toString() ?? '')?.toInt() ?? 0,
      isOpen: json['is_open'] as bool? ?? false,
      acceptsOrders: json['accepts_orders'] as bool? ?? true,
      closingTime: json['closing_time'] as String?,
      subsidyPerMeal: num.tryParse(json['subsidy_per_meal']?.toString() ?? '')?.toDouble(),
      categories: (json['categories'] as List<dynamic>?)
              ?.map(
                  (c) => MenuCategoryModel.fromJson(c as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  /// Parses GET /discovery/menu body: `{ is_open, closing_time, categories: [...] }`.
  factory VendorMenuModel.fromDiscoveryMenuList(
    Map<String, dynamic> raw,
    String vendorProfileId, {
    String businessName = '',
  }) {
    final catList = raw['categories'] as List<dynamic>? ?? [];
    final categories = <MenuCategoryModel>[];
    for (var i = 0; i < catList.length; i++) {
      final m = catList[i] as Map<String, dynamic>;
      final name =
          m['category_name'] as String? ?? m['name'] as String? ?? 'Menu';
      final items = (m['items'] as List<dynamic>?)
              ?.map((j) => MenuItemModel.fromJson(j as Map<String, dynamic>))
              .toList() ??
          [];
      categories.add(MenuCategoryModel(
        id: 'cat_$i',
        name: name,
        displayOrder: num.tryParse(m['display_order']?.toString() ?? '')?.toInt() ?? i,
        items: items,
      ));
    }
    return VendorMenuModel(
      vendorId: vendorProfileId,
      businessName: businessName.isEmpty ? 'Menu' : businessName,
      isOpen: raw['is_open'] as bool? ?? false,
      acceptsOrders: raw['accepts_orders'] as bool? ?? true,
      closingTime: raw['closing_time'] as String?,
      cuisine: raw['cuisine'] as String?,
      avgRating: num.tryParse(raw['avg_rating']?.toString() ?? '')?.toDouble() ?? 0.0,
      ratingCount: num.tryParse(raw['rating_count']?.toString() ?? '')?.toInt() ?? 0,
      logoUrl: raw['logo_url'] as String?,
      bannerUrl: raw['banner_url'] as String?,
      categories: categories,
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

  MenuCategoryModel copyWith({
    String? id,
    String? name,
    int? displayOrder,
    List<MenuItemModel>? items,
    int? itemCount, // Note: not used in class properties, but keeping for compatibility if it was used somewhere
  }) {
    return MenuCategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      displayOrder: displayOrder ?? this.displayOrder,
      items: items ?? this.items,
    );
  }

  factory MenuCategoryModel.fromJson(Map<String, dynamic> json) {
    return MenuCategoryModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      displayOrder: num.tryParse(json['display_order']?.toString() ?? '')?.toInt() ?? 0,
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

  static double _parseMoney(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? 0;
    return 0;
  }

  factory MenuItemModel.fromJson(Map<String, dynamic> json) {
    return MenuItemModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description'] as String?,
      basePrice: _parseMoney(json['base_price']),
      foodType: json['food_type']?.toString() ?? 'VEG',
      imageUrl: json['image_url'] as String?,
      isAvailable: json['is_available'] as bool? ?? true,
      isActive: json['is_active'] as bool? ?? true,
      attributes: json['attributes'] != null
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
    int? _i(dynamic v) => v == null ? null : num.tryParse(v.toString())?.toInt();
    return ItemAttributes(
      caloriesKcal: _i(json['calories_kcal']),
      proteinG: _i(json['protein_g']),
      isHealthy: json['is_healthy'] as bool?,
      spiceLevel: _i(json['spice_level']),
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
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      priceAdjustment: num.tryParse(json['price_adjustment']?.toString() ?? '')?.toDouble() ??
          num.tryParse(json['price_delta']?.toString() ?? '')?.toDouble() ??
          0,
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
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      price: MenuItemModel._parseMoney(json['price']),
    );
  }
}

