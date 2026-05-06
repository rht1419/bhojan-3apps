import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/bhojan_app_bar.dart';
import '../../../core/widgets/bhojan_error_state.dart';
import '../../../core/widgets/bhojan_skeleton_block.dart';
import '../providers/cart_provider.dart';
import '../widgets/cart_empty_state.dart';
import '../widgets/cart_item_row.dart';
import '../widgets/cart_summary_bar.dart';
import '../widgets/vendor_header_card.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartState = ref.watch(cartProvider);

    return Scaffold(
      appBar: BhojanAppBar(
        title: 'My Cart',
        actions: [
          if (cartState.value?.items.isNotEmpty == true)
            TextButton(
              onPressed: () {
                // Clear cart logic could go here
              },
              child: const Text('Clear'),
            ),
        ],
      ),
      body: cartState.when(
        data: (cart) {
          if (cart == null || cart.items.isEmpty) {
            return const CartEmptyState();
          }

          return Column(
            children: [
              VendorHeaderCard(
                vendorName: cart.vendorName,
                isOpen: cart.isVendorOpen,
                hint: cart.vendorHint,
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: cart.items.length,
                  separatorBuilder: (context, index) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = cart.items[index];
                    return CartItemRow(
                      item: item,
                      onIncrement: () {
                        ref.read(cartProvider.notifier).updateQuantity(item.id, item.quantity + 1);
                      },
                      onDecrement: () {
                        ref.read(cartProvider.notifier).updateQuantity(item.id, item.quantity - 1);
                      },
                      onRemove: () {
                        ref.read(cartProvider.notifier).removeItem(item.id);
                      },
                      onTap: () {
                        // Open U-30 Bottom Sheet in Edit mode
                        // Will implement this next
                      },
                    );
                  },
                ),
              ),
              CartSummaryBar(
                subtotal: cart.subtotal,
                tax: cart.tax,
                grandTotal: cart.grandTotal,
                hasItems: cart.items.isNotEmpty,
                onCheckout: () {
                  context.push('/checkout');
                },
              ),
            ],
          );
        },
        loading: () => _buildLoadingState(),
        error: (error, stack) => BhojanErrorState(
          title: 'Unable to load cart',
          message: error.toString(),
          onRetry: () => ref.refresh(cartProvider),
          onBack: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.all(16.0),
          child: BhojanSkeletonBlock(width: double.infinity, height: 80),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: 3,
            itemBuilder: (context, index) => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  BhojanSkeletonBlock(width: 48, height: 48),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        BhojanSkeletonBlock(width: 150, height: 16),
                        SizedBox(height: 8),
                        BhojanSkeletonBlock(width: 80, height: 12),
                      ],
                    ),
                  ),
                  BhojanSkeletonBlock(width: 80, height: 32),
                ],
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(16.0),
          child: BhojanSkeletonBlock(width: double.infinity, height: 120),
        ),
      ],
    );
  }
}
