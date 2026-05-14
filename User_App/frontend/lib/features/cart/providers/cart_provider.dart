import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../models/cart_model.dart';
import '../services/cart_service.dart';

/// Persists the last vendor+tenant context across navigations within the session.
/// Set by addItem() so the cart can auto-reload when revisited.
final cartVendorContextProvider =
    StateProvider<({String vendorId, String tenantId})?>((_) => null);

class CartNotifier extends AsyncNotifier<Cart?> {
  @override
  Future<Cart?> build() async {
    // Watch the context — when it changes, this rebuilds automatically
    final ctx = ref.watch(cartVendorContextProvider);
    if (ctx == null) return null;
    try {
      return await ref.read(cartServiceProvider).getCart(
            vendorId: ctx.vendorId,
            tenantId: ctx.tenantId,
          );
    } catch (_) {
      return null; // backend unreachable → show empty cart
    }
  }

  Future<void> loadCart({required String vendorId, required String tenantId}) async {
    // Setting context triggers build() to reload automatically
    ref.read(cartVendorContextProvider.notifier).state =
        (vendorId: vendorId, tenantId: tenantId);
  }

  Future<String?> addItem({
    required String vendorId,
    required String tenantId,
    required String menuItemId,
    String? variantId,
    List<String> addonIds = const [],
    int quantity = 1,
    String? notes,
  }) async {
    // Save context so the cart auto-reloads on next visit
    ref.read(cartVendorContextProvider.notifier).state =
        (vendorId: vendorId, tenantId: tenantId);

    final oldState = state;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
      () => ref.read(cartServiceProvider).addItem(
            vendorId: vendorId,
            tenantId: tenantId,
            menuItemId: menuItemId,
            variantId: variantId,
            addonIds: addonIds,
            quantity: quantity,
            notes: notes,
          ),
    );
    if (state.hasError) {
      final err = state.error;
      state = oldState;
      String message = 'Could not add item to cart.';
      if (err is DioException) {
        final data = err.response?.data;
        if (data is Map) {
          final msg = data['message'];
          if (msg is String && msg.isNotEmpty) message = msg;
        }
      }
      return message;
    }
    return null;
  }

  Future<void> updateQuantity(String cartItemId, int newQuantity) async {
    if (state.value == null) return;
    if (newQuantity < 1) {
      await removeItem(cartItemId);
      return;
    }

    final oldState = state.value!;
    // Optimistic update
    final newItems = oldState.items
        .map((item) =>
            item.id == cartItemId ? item.copyWith(quantity: newQuantity) : item)
        .toList();
    state = AsyncValue.data(oldState.copyWith(items: newItems));

    try {
      final ctx = ref.read(cartVendorContextProvider);
      if (ctx == null) {
        state = AsyncValue.data(oldState);
        return;
      }
      final updated = await ref
          .read(cartServiceProvider)
          .updateItem(
            cartItemId,
            vendorId: ctx.vendorId,
            tenantId: ctx.tenantId,
            quantity: newQuantity,
          );
      state = AsyncValue.data(updated);
    } catch (_) {
      state = AsyncValue.data(oldState); // revert
    }
  }

  Future<void> removeItem(String cartItemId) async {
    if (state.value == null) return;
    final oldState = state.value!;
    final ctx = ref.read(cartVendorContextProvider);
    if (ctx == null) return;

    // Optimistic update
    final newItems =
        oldState.items.where((item) => item.id != cartItemId).toList();
    state = AsyncValue.data(oldState.copyWith(items: newItems));

    try {
      final result =
          await ref.read(cartServiceProvider).removeItem(
                cartItemId,
                vendorId: ctx.vendorId,
                tenantId: ctx.tenantId,
              );
      if (result.cartEmpty) {
        state = const AsyncValue.data(null);
      } else {
        state = AsyncValue.data(result.cart);
      }
    } catch (_) {
      state = AsyncValue.data(oldState); // revert
    }
  }

  Future<void> clearCart() async {
    if (state.value == null) return;
    final vendorId = state.value!.vendorId;
    state = const AsyncValue.data(null);
    try {
      await ref.read(cartServiceProvider).clearCart(vendorId);
    } catch (_) {
      // best-effort — local state already cleared
    }
  }
}

final cartProvider = AsyncNotifierProvider<CartNotifier, Cart?>(() {
  return CartNotifier();
});
