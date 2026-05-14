import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bhojan_quantity_stepper.dart';
import '../models/order_tracker_model.dart';
import '../providers/order_tracker_provider.dart';

class EditOrderSheet extends ConsumerStatefulWidget {
  final String orderId;

  const EditOrderSheet({super.key, required this.orderId});

  @override
  ConsumerState<EditOrderSheet> createState() => _EditOrderSheetState();
}

class _EditOrderSheetState extends ConsumerState<EditOrderSheet> {
  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(orderTrackerProvider(widget.orderId));

    return stateAsync.when(
      data: (state) => _buildContent(context, state),
      loading: () => const SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
      error: (_, __) => const SizedBox(height: 200, child: Center(child: Text('Error loading order'))),
    );
  }

  Widget _buildContent(BuildContext context, OrderTrackerState state) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        left: 20,
        right: 20,
        top: 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Edit Order',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          
          // Items List
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: state.items.length,
              separatorBuilder: (_, __) => const Divider(height: 24),
              itemBuilder: (context, index) {
                final item = state.items[index];
                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name, style: AppTextStyles.labelLarge),
                          const SizedBox(height: 4),
                          Text('₹${item.unitPrice.toStringAsFixed(2)}', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600)),
                        ],
                      ),
                    ),
                    BhojanQuantityStepper(
                      quantity: item.quantity,
                      onIncrement: () {
                        ref.read(orderTrackerProvider(widget.orderId).notifier).updateQuantity(item.id, item.quantity + 1);
                      },
                      onDecrement: () {
                        ref.read(orderTrackerProvider(widget.orderId).notifier).updateQuantity(item.id, item.quantity - 1);
                      },
                    ),
                  ],
                );
              },
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Totals Panel
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.neutral,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _buildTotalRow('Subtotal', state.subtotal),
                const SizedBox(height: 8),
                _buildTotalRow('Taxes & Fees', state.tax + state.platformFee),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Updated Total', style: AppTextStyles.labelLarge.copyWith(fontSize: 16)),
                    Text('₹${state.grandTotal.toStringAsFixed(2)}', style: AppTextStyles.labelLarge.copyWith(fontSize: 16, color: AppColors.primary)),
                  ],
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 32),
          
          // Save Button
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Changes saved successfully')),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              child: Text(
                'Save Changes',
                style: AppTextStyles.labelLarge.copyWith(color: Colors.white, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalRow(String label, double value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600)),
        Text('₹${value.toStringAsFixed(2)}', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade700)),
      ],
    );
  }
}
