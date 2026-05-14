import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class BhojanPriceRow extends StatelessWidget {
  final String label;
  final String price;
  final bool isBold;
  final Color? labelColor;

  const BhojanPriceRow({
    super.key,
    required this.label,
    required this.price,
    this.isBold = false,
    this.labelColor,
  });

  @override
  Widget build(BuildContext context) {
    final style = isBold ? AppTextStyles.labelLarge : AppTextStyles.bodyMedium;
    final color = labelColor ?? AppColors.textPrimary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style.copyWith(color: color)),
          Text(price, style: style),
        ],
      ),
    );
  }
}




