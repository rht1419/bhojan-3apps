import 'package:bhojan_frontend/core/utils/api_datetime.dart';

class CartItem {
  final String id;
  final String menuId;
  final String name;
  final double basePrice;
  final double unitPrice; // post-variant price from API
  final double subtotal; // unitPrice * quantity
  final int quantity;
  final String? image;
  final bool isVeg;
  final String? instructions;
  final Variant? selectedVariant;
  final String? variantName;
  final List<AddOn> selectedAddOns;
  final List<Map<String, dynamic>> addons;

  CartItem({
    required this.id,
    required this.menuId,
    required this.name,
    required this.basePrice,
    double? unitPrice,
    double? subtotal,
    this.quantity = 1,
    this.image,
    this.isVeg = true,
    this.instructions,
    this.selectedVariant,
    this.variantName,
    this.selectedAddOns = const [],
    this.addons = const [],
  })  : unitPrice = unitPrice ?? basePrice,
        subtotal = subtotal ?? ((unitPrice ?? basePrice) * quantity);

  /// Line total from the API: (base + variant delta + add-ons per unit) × quantity.
  double get lineTotal => subtotal;

  /// Effective unit price for display (matches [lineTotal] / quantity).
  double get displayUnitPrice =>
      quantity > 0 ? lineTotal / quantity : unitPrice;

  double get totalPrice => lineTotal;

  static String _firstNonEmptyString(List<dynamic> values, {String fallback = ''}) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return fallback;
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final variantData = json['variant'] as Map<String, dynamic>?;
    final menuItemData = json['menu_item'] is Map<String, dynamic>
        ? json['menu_item'] as Map<String, dynamic>
        : null;
    final itemData = json['item'] is Map<String, dynamic>
        ? json['item'] as Map<String, dynamic>
        : null;
    final addonData = (json['addons'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final qty = (json['quantity'] as num?)?.toInt() ?? 1;
    final up = (json['unit_price'] as num?)?.toDouble() ??
        (json['base_price'] as num?)?.toDouble() ?? 0.0;

    final parsedVariant = variantData != null
        ? Variant.fromJson(variantData)
        : (json['variant_name'] != null || json['variant_id'] != null)
            ? Variant(
                id: json['variant_id'] as String? ?? '',
                name: json['variant_name'] as String? ?? '',
                price: (json['variant_price'] as num?)?.toDouble() ?? 0.0,
              )
            : null;

    return CartItem(
      id: json['id'] as String,
      menuId: (json['menu_item_id'] ?? json['item_id'] ?? json['menuId'] ?? '') as String,
      name: _firstNonEmptyString([
        json['name'],
        json['item_name'],
        json['title'],
        menuItemData?['name'],
        menuItemData?['item_name'],
        menuItemData?['title'],
        itemData?['name'],
        itemData?['item_name'],
        itemData?['title'],
        json['product_name'],
      ], fallback: 'Item'),
      basePrice: (json['base_price'] as num?)?.toDouble() ?? up,
      unitPrice: up,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? up * qty,
      quantity: qty,
      image: json['image_url'] as String?,
      isVeg: json['is_veg'] as bool? ?? true,
      instructions: (json['notes'] ?? json['instructions'] ?? json['special_instructions']) as String?,
      selectedVariant: parsedVariant,
      variantName: parsedVariant?.name ??
          _firstNonEmptyString([
            json['variant_name'],
            variantData?['name'],
          ]),
      selectedAddOns: addonData.map((a) => AddOn(
        id: a['id'] as String? ?? '',
        name: (a['name'] ?? a['addon_name']) as String? ?? '',
        price: (a['price'] as num?)?.toDouble() ?? 0.0,
      )).toList(),
      addons: addonData,
    );
  }

  CartItem copyWith({
    String? id,
    String? menuId,
    String? name,
    double? basePrice,
    double? unitPrice,
    double? subtotal,
    int? quantity,
    String? image,
    bool? isVeg,
    String? instructions,
    Variant? selectedVariant,
    String? variantName,
    List<AddOn>? selectedAddOns,
    List<Map<String, dynamic>>? addons,
  }) {
    return CartItem(
      id: id ?? this.id,
      menuId: menuId ?? this.menuId,
      name: name ?? this.name,
      basePrice: basePrice ?? this.basePrice,
      unitPrice: unitPrice ?? this.unitPrice,
      subtotal: subtotal ?? this.subtotal,
      quantity: quantity ?? this.quantity,
      image: image ?? this.image,
      isVeg: isVeg ?? this.isVeg,
      instructions: instructions ?? this.instructions,
      selectedVariant: selectedVariant ?? this.selectedVariant,
      variantName: variantName ?? this.variantName,
      selectedAddOns: selectedAddOns ?? this.selectedAddOns,
      addons: addons ?? this.addons,
    );
  }
}

class Variant {
  final String id;
  final String name;
  final double price;

  Variant({required this.id, required this.name, required this.price});

  factory Variant.fromJson(Map<String, dynamic> json) {
    return Variant(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AddOn {
  final String id;
  final String name;
  final double price;

  AddOn({required this.id, required this.name, required this.price});
}

class Cart {
  final String cartSessionId; // CRITICAL — used in POST /orders body
  final String vendorId;
  final String vendorName;
  final String tenantId;
  final bool isVendorOpen;
  final String vendorHint;
  final List<CartItem> items;
  final String status; // ACTIVE | EXPIRED | CHECKED_OUT
  final DateTime? expiresAt;
  final double promoDiscount;
  final double taxPreview;
  final double grandTotalPreview;

  Cart({
    this.cartSessionId = '',
    required this.vendorId,
    required this.vendorName,
    this.tenantId = '',
    required this.isVendorOpen,
    required this.vendorHint,
    required this.items,
    this.status = 'ACTIVE',
    this.expiresAt,
    this.promoDiscount = 0.0,
    this.taxPreview = 0.0,
    this.grandTotalPreview = 0.0,
  });

  double get subtotal =>
      items.fold(0.0, (sum, item) => sum + item.lineTotal);
  double get tax => taxPreview > 0 ? taxPreview : subtotal * 0.05;
  double get grandTotal =>
      grandTotalPreview > 0 ? grandTotalPreview : subtotal + tax - promoDiscount;

  factory Cart.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final vendorInfo = json['vendor'] is Map
        ? Map<String, dynamic>.from(json['vendor'] as Map)
        : null;

    String resolvedVendorName = '';
    for (final candidate in [
      json['vendor_name'],
      json['vendorName'],
      vendorInfo?['business_name'],
      vendorInfo?['name'],
      vendorInfo?['title'],
      vendorInfo?['store_name'],
    ]) {
      if (candidate is String && candidate.trim().isNotEmpty) {
        resolvedVendorName = candidate.trim();
        break;
      }
    }

    return Cart(
      cartSessionId: (json['cart_id'] ?? json['id'] ?? '') as String,
      vendorId: (json['vendor_id'] ?? vendorInfo?['id'] ?? '') as String,
      vendorName: resolvedVendorName,
      tenantId: (json['tenant_id'] as String?) ?? '',
      isVendorOpen: json['is_vendor_open'] as bool? ?? true,
      vendorHint: json['vendor_hint'] as String? ?? '',
      items: rawItems.map(CartItem.fromJson).toList(),
      status: json['status'] as String? ?? 'ACTIVE',
      expiresAt: tryParseApiDateTimeToLocal(json['expires_at']?.toString()),
      promoDiscount: (json['promo_discount'] as num?)?.toDouble() ?? 0.0,
      taxPreview: (json['tax_preview'] as num?)?.toDouble() ?? 0.0,
      grandTotalPreview: (json['grand_total_preview'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Cart copyWith({
    String? cartSessionId,
    String? vendorId,
    String? vendorName,
    String? tenantId,
    bool? isVendorOpen,
    String? vendorHint,
    List<CartItem>? items,
    String? status,
    DateTime? expiresAt,
    double? promoDiscount,
    double? taxPreview,
    double? grandTotalPreview,
  }) {
    return Cart(
      cartSessionId: cartSessionId ?? this.cartSessionId,
      vendorId: vendorId ?? this.vendorId,
      vendorName: vendorName ?? this.vendorName,
      tenantId: tenantId ?? this.tenantId,
      isVendorOpen: isVendorOpen ?? this.isVendorOpen,
      vendorHint: vendorHint ?? this.vendorHint,
      items: items ?? this.items,
      status: status ?? this.status,
      expiresAt: expiresAt ?? this.expiresAt,
      promoDiscount: promoDiscount ?? this.promoDiscount,
      taxPreview: taxPreview ?? this.taxPreview,
      grandTotalPreview: grandTotalPreview ?? this.grandTotalPreview,
    );
  }
}
