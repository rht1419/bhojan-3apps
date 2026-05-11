import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../orders/utils/order_display_utils.dart';

class OrderConfirmationScreen extends ConsumerWidget {
  final String orderId;
  /// Backend `order_number` for short display (e.g. matches Order Details / My Orders).
  final String? orderNumber;
  final String? vendorName;
  final String? itemName;
  final String? deliveryTypeLabel;

  const OrderConfirmationScreen({
    super.key,
    required this.orderId,
    this.orderNumber,
    this.vendorName,
    this.itemName,
    this.deliveryTypeLabel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 16),
                        // --- Success Icon ---
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withOpacity(0.3),
                                blurRadius: 24,
                                offset: const Offset(0, 8),
                              )
                            ],
                          ),
                          child: const Icon(Icons.check_circle_outline,
                              color: Colors.white, size: 48),
                        ),
                        const SizedBox(height: 24),

                        // --- Title ---
                        Text(
                          'Order Placed',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // --- Order ref (short display; same logic as My Orders / details) ---
                        Builder(
                          builder: (context) {
                            final display =
                                shortOrderDisplay(orderNumber, orderId: orderId);
                            return InkWell(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: orderId));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Order ID copied'),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Order $display',
                                      style: AppTextStyles.bodyLarge.copyWith(
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.copy,
                                      size: 16,
                                      color: Colors.grey.shade600,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 32),

                        // --- Status Card ---
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.grey.shade200),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              )
                            ],
                          ),
                          child: Column(
                            children: [
                              // Top Map/Banner Placeholder
                              Container(
                                height: 120,
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFFE0E0E0),
                                      Color(0xFFF5F5F5)
                                    ],
                                  ),
                                  borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(16)),
                                ),
                                alignment: Alignment.bottomLeft,
                                padding: const EdgeInsets.all(16),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                          color: Colors.black.withOpacity(0.1),
                                          blurRadius: 4)
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.schedule,
                                              size: 14,
                                              color: AppColors.primary),
                                          const SizedBox(width: 4),
                                          Text(
                                            'ESTIMATED READY TIME',
                                            style: AppTextStyles.labelMedium
                                                .copyWith(
                                                    fontSize: 10,
                                                    letterSpacing: 0.5),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '25–35 min',
                                        style: AppTextStyles.headlineSmall
                                            .copyWith(fontSize: 18),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              // Vendor Info
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: AppColors.neutral,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.restaurant,
                                          color: Colors.grey, size: 20),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            itemName?.isNotEmpty == true
                                                ? itemName!
                                                : 'Your order item',
                                            style: AppTextStyles.labelLarge
                                                .copyWith(fontSize: 15),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            (vendorName?.isNotEmpty == true
                                                ? '$vendorName is preparing your order...'
                                                : 'Preparing your order...'),
                                            style: AppTextStyles.bodyMedium
                                                .copyWith(
                                                    color:
                                                        Colors.grey.shade600),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Divider(
                                  height: 1,
                                  color: Colors.grey.shade200,
                                  indent: 16,
                                  endIndent: 16),
                              // Pickup Info
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: AppColors.neutral,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.storefront,
                                          color: Colors.grey, size: 20),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            deliveryTypeLabel == 'Desk Delivery'
                                                ? 'Desk Delivery'
                                                : deliveryTypeLabel ==
                                                        'Takeaway'
                                                    ? 'Pickup at Counter'
                                                    : 'Dine In',
                                            style: AppTextStyles.labelLarge
                                                .copyWith(fontSize: 15),
                                          ),
                                          const SizedBox(height: 2),
                                          Text('Please show your order number.',
                                              style: AppTextStyles.bodyMedium
                                                  .copyWith(
                                                      color: Colors
                                                          .grey.shade600)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                    // --- Action Buttons ---
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            onPressed: () => context.push(
                                '/orders/$orderId/track'), // Navigate to track order
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(28)),
                              elevation: 0,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('Track Order',
                                    style: AppTextStyles.labelLarge.copyWith(
                                        color: Colors.white, fontSize: 16)),
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_forward,
                                    color: Colors.white, size: 20),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            onPressed: () => context
                                .push('/orders'), // Navigate to my orders
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(
                                  0xFFB5F5D1), // Light green from image
                              foregroundColor: AppColors.primary,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(28)),
                              elevation: 0,
                            ),
                            child: Text('My Orders',
                                style: AppTextStyles.labelLarge.copyWith(
                                    color: AppColors.primary, fontSize: 16)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextButton(
                          onPressed: () => context.go('/home'),
                          child: Text('Back to Home',
                              style: AppTextStyles.labelLarge.copyWith(
                                  color: AppColors.primary, fontSize: 15)),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
