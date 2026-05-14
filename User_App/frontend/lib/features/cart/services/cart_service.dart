import 'package:user_app/core/api/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/cart_model.dart';

class CartService {
  final ApiClient _client;

  CartService(this._client);

  /// EP-102 GET /cart — fetches the active cart for vendorId + tenantId.
  Future<Cart?> getCart({required String vendorId, required String tenantId}) async {
    final res = await _client.get(
      ApiEndpoints.cartGet,
      queryParameters: {'vendor_id': vendorId, 'tenant_id': tenantId},
    );
    final body = res.data as Map<String, dynamic>;
    if (body['data'] == null) return null;
    return Cart.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// Repeat-order path: multiple POSTs without a GET after each line (much faster than [addItem] in a loop).
  Future<Cart> addManyItemsThenFetch({
    required String vendorId,
    required String tenantId,
    required List<
            ({
              String menuItemId,
              String? variantId,
              int quantity,
              String? notes,
            })>
        lines,
  }) async {
    for (final line in lines) {
      await _client.post(ApiEndpoints.cartAddItem, data: {
        'vendor_id': vendorId,
        'tenant_id': tenantId,
        'menu_item_id': line.menuItemId,
        if (line.variantId != null) 'variant_id': line.variantId,
        'quantity': line.quantity,
        if (line.notes != null && line.notes!.trim().isNotEmpty) 'notes': line.notes,
      });
    }
    final refreshed = await getCart(vendorId: vendorId, tenantId: tenantId);
    return refreshed ??
        Cart(
          vendorId: vendorId,
          vendorName: '',
          tenantId: tenantId,
          isVendorOpen: true,
          vendorHint: '',
          items: const [],
        );
  }

  /// EP-102 POST /cart/items — adds a new item to the cart.
  Future<Cart> addItem({
    required String vendorId,
    required String tenantId,
    required String menuItemId,
    String? variantId,
    List<String> addonIds = const [],
    int quantity = 1,
    String? notes,
  }) async {
    await _client.post(ApiEndpoints.cartAddItem, data: {
      'vendor_id': vendorId,
      'tenant_id': tenantId,
      'menu_item_id': menuItemId,
      if (variantId != null) 'variant_id': variantId,
      if (addonIds.isNotEmpty) 'addon_ids': addonIds,
      'quantity': quantity,
      if (notes != null) 'notes': notes,
    });
    final refreshed = await getCart(vendorId: vendorId, tenantId: tenantId);
    return refreshed ??
        Cart(
          vendorId: vendorId,
          vendorName: '',
          tenantId: tenantId,
          isVendorOpen: true,
          vendorHint: '',
          items: const [],
        );
  }

  /// EP-103 PATCH /cart/items/:id — updates quantity or notes for a cart item.
  Future<Cart> updateItem(
    String cartItemId, {
    required String vendorId,
    required String tenantId,
    int? quantity,
    String? notes,
  }) async {
    await _client.dio.patch(
      ApiEndpoints.cartUpdateItem(cartItemId),
      data: {
        if (quantity != null) 'quantity': quantity,
        if (notes != null) 'notes': notes,
      },
    );
    final refreshed = await getCart(vendorId: vendorId, tenantId: tenantId);
    return refreshed ??
        Cart(
          vendorId: vendorId,
          vendorName: '',
          tenantId: tenantId,
          isVendorOpen: true,
          vendorHint: '',
          items: const [],
        );
  }

  /// EP-104 DELETE /cart/items/:id — removes one item from the cart.
  /// Returns `cart_empty: true` when the cart becomes empty.
  Future<({Cart? cart, bool cartEmpty})> removeItem(
    String cartItemId, {
    required String vendorId,
    required String tenantId,
  }) async {
    await _client.delete(ApiEndpoints.cartRemoveItem(cartItemId));
    final refreshed = await getCart(vendorId: vendorId, tenantId: tenantId);
    if (refreshed == null || refreshed.items.isEmpty) {
      return (cart: null, cartEmpty: true);
    }
    return (cart: refreshed, cartEmpty: false);
  }

  /// EP-105 DELETE /cart?vendor_id= — clears the entire cart for a vendor.
  Future<void> clearCart(String vendorId) async {
    await _client.dio.delete(
      ApiEndpoints.cartClear,
      queryParameters: {'vendor_id': vendorId},
    );
  }
}

final cartServiceProvider = Provider<CartService>((ref) {
  return CartService(ref.read(apiClientProvider));
});

