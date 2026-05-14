import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/bhojan_bottom_sticky_bar.dart';
import '../../../../core/widgets/bhojan_buttons.dart';
import '../../../../core/widgets/bhojan_price_row.dart';

class CartSummaryBar extends StatelessWidget {
  final double subtotal;
  final double tax;
  final double grandTotal;
  final bool hasItems;
  final VoidCallback onCheckout;

  const CartSummaryBar({
    super.key,
    required this.subtotal,
    required this.tax,
    required this.grandTotal,
    required this.hasItems,
    required this.onCheckout,
  });

  @override
  Widget build(BuildContext context) {
    return BhojanBottomStickyBar(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BhojanPriceRow(
            label: 'Subtotal',
            price: '₹${subtotal.toStringAsFixed(2)}',
          ),
          BhojanPriceRow(
            label: 'Tax (Estimated)',
            price: '₹${tax.toStringAsFixed(2)}',
            labelColor: Colors.grey,
          ),
          const Divider(height: 16),
          BhojanPriceRow(
            label: 'Grand Total',
            price: '₹${grandTotal.toStringAsFixed(2)}',
            isBold: true,
          ),
          const SizedBox(height: 16),
          BhojanPrimaryButton(
            text: 'Review & Checkout',
            onPressed: hasItems ? onCheckout : null,
          ),
        ],
      ),
    );
  }
}
