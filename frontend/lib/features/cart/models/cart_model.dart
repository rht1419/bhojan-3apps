import 'package:flutter/foundation.dart';

class CartItem {
  final String id;
  final String menuId;
  final String name;
  final double basePrice;
  final int quantity;
  final String? image;
  final bool isVeg;
  final String? instructions;
  final Variant? selectedVariant;
  final List<AddOn> selectedAddOns;

  CartItem({
    required this.id,
    required this.menuId,
    required this.name,
    required this.basePrice,
    this.quantity = 1,
    this.image,
    this.isVeg = true,
    this.instructions,
    this.selectedVariant,
    this.selectedAddOns = const [],
  });

  double get unitPrice {
    double price = basePrice;
    if (selectedVariant != null) {
      price = selectedVariant!.price; // Base price is replaced by variant price
    }
    for (final addOn in selectedAddOns) {
      price += addOn.price; // Add-on prices are relative
    }
    return price;
  }

  double get totalPrice => unitPrice * quantity;

  CartItem copyWith({
    String? id,
    String? menuId,
    String? name,
    double? basePrice,
    int? quantity,
    String? image,
    bool? isVeg,
    String? instructions,
    Variant? selectedVariant,
    List<AddOn>? selectedAddOns,
  }) {
    return CartItem(
      id: id ?? this.id,
      menuId: menuId ?? this.menuId,
      name: name ?? this.name,
      basePrice: basePrice ?? this.basePrice,
      quantity: quantity ?? this.quantity,
      image: image ?? this.image,
      isVeg: isVeg ?? this.isVeg,
      instructions: instructions ?? this.instructions,
      selectedVariant: selectedVariant ?? this.selectedVariant,
      selectedAddOns: selectedAddOns ?? this.selectedAddOns,
    );
  }
}

class Variant {
  final String id;
  final String name;
  final double price;

  Variant({required this.id, required this.name, required this.price});
}

class AddOn {
  final String id;
  final String name;
  final double price;

  AddOn({required this.id, required this.name, required this.price});
}

class Cart {
  final String vendorId;
  final String vendorName;
  final bool isVendorOpen;
  final String vendorHint;
  final List<CartItem> items;

  Cart({
    required this.vendorId,
    required this.vendorName,
    required this.isVendorOpen,
    required this.vendorHint,
    required this.items,
  });

  double get subtotal => items.fold(0, (sum, item) => sum + item.totalPrice);
  double get tax => subtotal * 0.05; // 5% tax mock
  double get grandTotal => subtotal + tax;

  Cart copyWith({
    String? vendorId,
    String? vendorName,
    bool? isVendorOpen,
    String? vendorHint,
    List<CartItem>? items,
  }) {
    return Cart(
      vendorId: vendorId ?? this.vendorId,
      vendorName: vendorName ?? this.vendorName,
      isVendorOpen: isVendorOpen ?? this.isVendorOpen,
      vendorHint: vendorHint ?? this.vendorHint,
      items: items ?? this.items,
    );
  }
}
