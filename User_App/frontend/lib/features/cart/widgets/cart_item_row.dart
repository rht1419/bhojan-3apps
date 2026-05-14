import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bhojan_quantity_stepper.dart';
import '../models/cart_model.dart';

class CartItemRow extends StatelessWidget {
  final CartItem item;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onRemove;
  final VoidCallback onTap;

  const CartItemRow({
    super.key,
    required this.item,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemove,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onRemove(),
      background: Container(
        color: AppColors.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: const Icon(Icons.delete_outline, color: AppColors.white),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Veg/Non-veg icon
              Container(
                margin: const EdgeInsets.only(top: 4, right: 12),
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: item.isVeg ? AppColors.success : AppColors.error,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Center(
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: item.isVeg ? AppColors.success : AppColors.error,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: AppTextStyles.labelLarge,
                    ),
                    if (item.selectedVariant != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          'Variant: ${item.selectedVariant!.name}',
                          style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey, fontSize: 12),
                        ),
                      ),
                    if (item.selectedAddOns.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2.0),
                        child: Text(
                          'Add-ons: ${item.selectedAddOns.map((e) => e.name).join(', ')}',
                          style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey, fontSize: 12),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      '₹${item.displayUnitPrice.toStringAsFixed(2)} each',
                      style: AppTextStyles.labelLarge,
                    ),
                    if (item.instructions != null && item.instructions!.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.neutral,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.note_alt_outlined, size: 14, color: Colors.grey),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '"${item.instructions}"',
                                style: AppTextStyles.bodyMedium.copyWith(fontSize: 12, fontStyle: FontStyle.italic),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  BhojanQuantityStepper(
                    quantity: item.quantity,
                    onIncrement: onIncrement,
                    onDecrement: item.quantity > 1 ? onDecrement : onRemove,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '₹${item.totalPrice.toStringAsFixed(2)}',
                    style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
