import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/cart_model.dart';

// AsyncNotifier to handle loading, data, and error states
class CartNotifier extends AsyncNotifier<Cart?> {
  @override
  Future<Cart?> build() async {
    return _fetchCart();
  }

  Future<Cart?> _fetchCart() async {
    // Simulate network delay
    await Future.delayed(const Duration(milliseconds: 800));

    // Mock initial data
    return Cart(
      vendorId: 'v123',
      vendorName: 'The Spicy Kitchen',
      isVendorOpen: true,
      vendorHint: 'Delivery by 1:30 PM',
      items: [
        CartItem(
          id: 'ci_1',
          menuId: 'm_1',
          name: 'Paneer Tikka Masala',
          basePrice: 250,
          quantity: 2,
          isVeg: true,
        ),
        CartItem(
          id: 'ci_2',
          menuId: 'm_2',
          name: 'Garlic Naan',
          basePrice: 40,
          quantity: 3,
          isVeg: true,
        ),
      ],
    );
  }

  Future<void> updateQuantity(String itemId, int newQuantity) async {
    if (state.value == null) return;
    if (newQuantity < 1) return;

    // Optimistic update
    final oldState = state.value!;
    final newItems = oldState.items.map((item) {
      if (item.id == itemId) {
        return item.copyWith(quantity: newQuantity);
      }
      return item;
    }).toList();

    state = AsyncValue.data(oldState.copyWith(items: newItems));

    try {
      // Simulate EP-103
      await Future.delayed(const Duration(milliseconds: 300));
      // In a real app, if it fails, we revert.
    } catch (e) {
      // Revert on error
      state = AsyncValue.data(oldState);
      state = AsyncValue.error('Failed to update quantity', StackTrace.current);
    }
  }

  Future<void> removeItem(String itemId) async {
    if (state.value == null) return;

    // Optimistic update
    final oldState = state.value!;
    final newItems = oldState.items.where((item) => item.id != itemId).toList();

    state = AsyncValue.data(oldState.copyWith(items: newItems));

    try {
      // Simulate EP-104
      await Future.delayed(const Duration(milliseconds: 300));
    } catch (e) {
      // Revert on error
      state = AsyncValue.data(oldState);
      state = AsyncValue.error('Failed to remove item', StackTrace.current);
    }
  }

  Future<void> addItem(CartItem item) async {
    // Simulate EP-102
    if (state.value == null) return;
    
    final oldState = state.value!;
    final newItems = List<CartItem>.from(oldState.items)..add(item);
    
    state = AsyncValue.data(oldState.copyWith(items: newItems));
    
    await Future.delayed(const Duration(milliseconds: 300));
  }

  Future<void> updateItem(CartItem updatedItem) async {
    // Simulate EP-103 for variants/addons
    if (state.value == null) return;
    
    final oldState = state.value!;
    final newItems = oldState.items.map((item) {
      if (item.id == updatedItem.id) return updatedItem;
      return item;
    }).toList();
    
    state = AsyncValue.data(oldState.copyWith(items: newItems));
    
    await Future.delayed(const Duration(milliseconds: 300));
  }
}

final cartProvider = AsyncNotifierProvider<CartNotifier, Cart?>(() {
  return CartNotifier();
});
