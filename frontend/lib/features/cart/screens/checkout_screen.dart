import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/cart_provider.dart';
import '../providers/checkout_provider.dart';

class CheckoutScreen extends ConsumerWidget {
  const CheckoutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartState = ref.watch(cartProvider);
    final checkoutState = ref.watch(checkoutProvider);

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.neutral,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Checkout',
          style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.primary),
          onPressed: () => context.pop(),
        ),
      ),
      body: cartState.when(
        data: (cart) {
          if (cart == null || cart.items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.shopping_cart_outlined,
                      size: 56,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Your cart is empty',
                      style: AppTextStyles.headlineSmall.copyWith(fontSize: 20),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Add items from the menu to continue checkout.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: 220,
                      child: ElevatedButton(
                        onPressed: () => context.go('/home'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Browse Menu'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => context.push('/orders'),
                      child: const Text('Go to Orders'),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    // --- Order Summary Card (Vendor + Items) ---
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                // Vendor Logo Placeholder
                                Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    cart.vendorName.isNotEmpty ? cart.vendorName.substring(0, 1) : '',
                                    style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        cart.vendorName,
                                        style: AppTextStyles.headlineSmall.copyWith(fontSize: 18),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${cart.items.length} items • Estimated arrival: 25-35 min',
                                        style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(height: 1, color: Colors.grey.shade200),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Column(
                              children: cart.items.map((item) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12.0),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade200,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${item.quantity}x',
                                          style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade700),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(item.name, style: AppTextStyles.bodyLarge),
                                            if (item.selectedVariant != null)
                                              Padding(
                                                padding: const EdgeInsets.only(top: 2.0),
                                                child: Text(
                                                  item.selectedVariant!.name,
                                                  style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500, fontSize: 12),
                                                ),
                                              ),
                                            if (item.selectedAddOns.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(top: 2.0),
                                                child: Text(
                                                  '+ ${item.selectedAddOns.map((a) => a.name).join(', ')}',
                                                  style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500, fontSize: 12),
                                                ),
                                              ),
                                            if (item.instructions != null && item.instructions!.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(top: 2.0),
                                                child: Text(
                                                  '📝 ${item.instructions!}',
                                                  style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500, fontSize: 12, fontStyle: FontStyle.italic),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '₹${item.totalPrice.toStringAsFixed(2)}',
                                        style: AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // --- PICKUP TIME ---
                    Text('PICKUP TIME', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade700, letterSpacing: 0.5)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => ref.read(checkoutProvider.notifier).setOrderType(OrderType.instant),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              decoration: BoxDecoration(
                                color: checkoutState.orderType == OrderType.instant ? AppColors.primary.withOpacity(0.08) : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: checkoutState.orderType == OrderType.instant ? AppColors.primary : Colors.grey.shade300,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Icon(Icons.bolt, color: checkoutState.orderType == OrderType.instant ? AppColors.primary : Colors.grey.shade600),
                                  const SizedBox(height: 8),
                                  Text('Instant', style: AppTextStyles.labelLarge.copyWith(color: AppColors.textPrimary)),
                                  const SizedBox(height: 4),
                                  Text('ASAP (25-35m)', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600, fontSize: 12)),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GestureDetector(
                            onTap: () async {
                              ref.read(checkoutProvider.notifier).setOrderType(OrderType.preOrder);
                              final date = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(const Duration(days: 7)),
                              );
                              if (date != null && context.mounted) {
                                final time = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay.now(),
                                );
                                if (time != null) {
                                  ref.read(checkoutProvider.notifier).setSchedule(date, time);
                                }
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              decoration: BoxDecoration(
                                color: checkoutState.orderType == OrderType.preOrder ? AppColors.primary.withOpacity(0.08) : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: checkoutState.orderType == OrderType.preOrder ? AppColors.primary : Colors.grey.shade300,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Icon(Icons.schedule, color: checkoutState.orderType == OrderType.preOrder ? AppColors.primary : Colors.grey.shade600),
                                  const SizedBox(height: 8),
                                  Text('Schedule', style: AppTextStyles.labelLarge.copyWith(color: AppColors.textPrimary)),
                                  const SizedBox(height: 4),
                                  Text(
                                    checkoutState.scheduledTime != null 
                                        ? '${DateFormat('MMM d').format(checkoutState.scheduledDate ?? DateTime.now())}, ${checkoutState.scheduledTime!.format(context)}' 
                                        : 'Pick a time', 
                                    style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // --- DELIVERY TYPE PICKER ---
                    Text('HOW DO YOU WANT YOUR ORDER?',
                        style: AppTextStyles.labelMedium.copyWith(
                            color: Colors.grey.shade700, letterSpacing: 0.5)),
                    const SizedBox(height: 12),
                    Row(
                      children: DeliveryType.values.map((type) {
                        final isSelected =
                            checkoutState.deliveryType == type;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => ref
                                .read(checkoutProvider.notifier)
                                .setDeliveryType(type),
                            child: Container(
                              margin: EdgeInsets.only(
                                right: type != DeliveryType.deskDelivery
                                    ? 8
                                    : 0,
                              ),
                              padding: const EdgeInsets.symmetric(
                                  vertical: 14, horizontal: 4),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary.withValues(alpha: 0.08)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : Colors.grey.shade300,
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(type.emoji,
                                      style:
                                          const TextStyle(fontSize: 22)),
                                  const SizedBox(height: 6),
                                  Text(
                                    type.label,
                                    style: AppTextStyles.labelLarge
                                        .copyWith(
                                      fontSize: 11,
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.textPrimary,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    // Desk number field — only shown for DESK_DELIVERY
                    if (checkoutState.deliveryType ==
                        DeliveryType.deskDelivery) ...[
                      const SizedBox(height: 12),
                      TextField(
                        onChanged: (val) => ref
                            .read(checkoutProvider.notifier)
                            .setDeliveryAddress(val),
                        decoration: InputDecoration(
                          hintText: 'Desk / Seat number  e.g. "Desk 4B, Engineering"',
                          hintStyle: AppTextStyles.bodyLarge
                              .copyWith(color: Colors.grey.shade400),
                          prefixIcon: const Icon(Icons.place_outlined,
                              color: AppColors.primary),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                BorderSide(color: Colors.grey.shade200),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                BorderSide(color: Colors.grey.shade200),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: AppColors.primary),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 16),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),

                    // --- SPECIAL INSTRUCTIONS ---
                    Text('SPECIAL INSTRUCTIONS', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade700, letterSpacing: 0.5)),
                    const SizedBox(height: 12),
                    TextField(
                      onChanged: (val) => ref.read(checkoutProvider.notifier).setInstructions(val),
                      decoration: InputDecoration(
                        hintText: 'E.g., Please leave at the door...',
                        hintStyle: AppTextStyles.bodyLarge.copyWith(color: Colors.grey.shade400),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(color: AppColors.primary),
                        ),
                        contentPadding: const EdgeInsets.all(16),
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 24),

                    // --- PAYMENT METHOD ---
                    Text('PAYMENT METHOD',
                        style: AppTextStyles.labelMedium.copyWith(
                            color: Colors.grey.shade700, letterSpacing: 0.5)),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.payments_outlined,
                              color: AppColors.primary),
                        ),
                        title: Text('Cash on Delivery',
                            style: AppTextStyles.bodyLarge
                                .copyWith(fontWeight: FontWeight.w600)),
                        subtitle: Text('Pay when you receive your order',
                            style: AppTextStyles.bodyMedium
                                .copyWith(color: Colors.grey.shade500)),
                        trailing: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primary,
                            border: Border.all(
                                color: AppColors.primary, width: 2),
                          ),
                          child: const Icon(Icons.check,
                              color: Colors.white, size: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // --- TOTALS ---
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          _buildPricingRow('Subtotal', cart.subtotal),
                          const SizedBox(height: 12),
                          _buildPricingRow('Taxes & Fees', cart.tax),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16.0),
                            child: Divider(height: 1),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Total', style: AppTextStyles.headlineSmall.copyWith(fontSize: 18)),
                              Text(
                                '₹${cart.grandTotal.toStringAsFixed(2)}',
                                style: AppTextStyles.headlineSmall.copyWith(fontSize: 18),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    if (checkoutState.error != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.error.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          checkoutState.error!,
                          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.error),
                        ),
                      )
                    ],
                    
                    const SizedBox(height: 32),
                  ],
                ),
              ),
              
              // --- BOTTOM SUBMIT BAR ---
              Container(
                padding: EdgeInsets.only(
                  left: 16, right: 16, top: 16, bottom: MediaQuery.of(context).padding.bottom + 16
                ),
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, -4)),
                  ],
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: checkoutState.isValid && !checkoutState.isSubmitting
                        ? () async {
                            final placed = await ref.read(checkoutProvider.notifier).submitOrder();
                            if (placed != null && context.mounted) {
                              context.push(
                                '/order-confirmation/${placed.orderId}',
                                extra: {
                                  'vendorName': cart.vendorName,
                                  'itemName': cart.items.isNotEmpty ? cart.items.first.name : null,
                                  'deliveryType': checkoutState.deliveryType.label,
                                  'orderNumber': placed.orderNumber,
                                },
                              );
                            }
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      disabledBackgroundColor: AppColors.primary.withOpacity(0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: checkoutState.isSubmitting
                        ? const SizedBox(
                            width: 24, height: 24,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Place Order',
                                style: AppTextStyles.labelLarge.copyWith(color: Colors.white, fontSize: 16),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => const Center(child: Text('Error loading cart')),
      ),
    );
  }

  Widget _buildPricingRow(String label, double price) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.bodyLarge.copyWith(color: Colors.grey.shade700)),
        Text('₹${price.toStringAsFixed(2)}', style: AppTextStyles.bodyLarge.copyWith(color: Colors.grey.shade700)),
      ],
    );
  }
}
