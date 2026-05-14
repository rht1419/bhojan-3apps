import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/bhojan_empty_state.dart';
import '../../../../core/widgets/bhojan_buttons.dart';

class CartEmptyState extends StatelessWidget {
  const CartEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return BhojanEmptyState(
      icon: Icons.shopping_cart_outlined,
      title: 'Your cart is empty',
      subtitle: 'Looks like you haven\'t added anything to your cart yet.',
      primaryAction: BhojanPrimaryButton(
        text: 'Browse Menu',
        onPressed: () {
          // Navigates back to the vendor menu (U-20) if we are in cart, or home if unknown
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/home');
          }
        },
      ),
      secondaryAction: BhojanSecondaryButton(
        text: 'Go to Orders',
        onPressed: () {
          // Navigate to Orders (U-35)
          context.push('/orders');
        },
      ),
    );
  }
}
