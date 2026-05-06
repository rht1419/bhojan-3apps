import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/providers/vendor_orders_provider.dart';

class VendorCapacityWidget extends ConsumerWidget {
  const VendorCapacityWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersState = ref.watch(vendorOrdersProvider).value;
    if (ordersState == null) return const SizedBox.shrink();

    final percent = (ordersState.currentCapacity / ordersState.maxCapacity).clamp(0.0, 1.0);
    final remaining = ordersState.maxCapacity - ordersState.currentCapacity;
    
    Color progressColor = AppColors.primary;
    if (percent > 0.8) progressColor = AppColors.error;
    else if (percent > 0.5) progressColor = Colors.orange;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kitchen Capacity', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text('${ordersState.currentCapacity}/${ordersState.maxCapacity}', 
                        style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: progressColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text('$remaining slots left', 
                          style: AppTextStyles.labelMedium.copyWith(color: progressColor, fontSize: 10)
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              IconButton(
                onPressed: () => ref.read(vendorOrdersProvider.notifier).refreshCapacity(),
                icon: const Icon(Icons.refresh, size: 20, color: Colors.grey),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percent,
              backgroundColor: Colors.grey.shade100,
              color: progressColor,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    ordersState.isAcceptingOrders ? Icons.check_circle : Icons.do_not_disturb_on,
                    color: ordersState.isAcceptingOrders ? Colors.green : AppColors.error,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    ordersState.isAcceptingOrders ? 'Accepting Orders' : 'Paused',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: ordersState.isAcceptingOrders ? Colors.green : AppColors.error,
                    ),
                  ),
                ],
              ),
              Switch.adaptive(
                value: ordersState.isAcceptingOrders,
                onChanged: (val) => ref.read(vendorOrdersProvider.notifier).toggleAcceptingOrders(val),
                activeColor: Colors.green,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
