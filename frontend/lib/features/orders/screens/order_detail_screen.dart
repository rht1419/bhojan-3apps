import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bhojan_app_bar.dart';
import '../models/order_tracker_model.dart';
import '../providers/order_tracker_provider.dart';
import '../widgets/edit_order_sheet.dart';
import '../widgets/cancel_order_modal.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  double? _lastKnownTotal;

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(orderTrackerProvider(widget.orderId));

    ref.listen(orderTrackerProvider(widget.orderId), (prev, next) {
      if (!next.hasValue) return;
      final newTotal = next.value!.totalAmount;
      if (_lastKnownTotal != null &&
          (_lastKnownTotal! - newTotal).abs() > 0.01) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Your order was updated by the vendor. New total: ₹${newTotal.toStringAsFixed(2)}',
            ),
            backgroundColor: Colors.amber.shade700,
            duration: const Duration(seconds: 6),
          ),
        );
      }
      _lastKnownTotal = newTotal;
    });

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: const BhojanAppBar(title: 'Order Details'),
      body: stateAsync.when(
        data: (state) => _buildContent(context, state, ref),
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        error: (_, __) => const Center(child: Text('Could not load order details')),
      ),
    );
  }

  Widget _buildContent(BuildContext context, OrderTrackerState state, WidgetRef ref) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Order #${widget.orderId}', style: AppTextStyles.headlineSmall),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(state.currentStatus).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      state.currentStatus.name.toUpperCase(),
                      style: AppTextStyles.labelMedium.copyWith(color: _getStatusColor(state.currentStatus)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                DateFormat('MMM dd, yyyy • h:mm a').format(state.timeline[OrderStatus.placed] ?? DateTime.now()),
                style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
              ),
              const SizedBox(height: 24),

              // Rejection reason banner — shown only for rejected orders
              if (state.currentStatus == OrderStatus.rejected) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.cancel_outlined, color: Colors.red.shade600, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Order Rejected',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.red.shade700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        state.rejectionReason != null
                            ? 'Reason: ${state.rejectionReason}'
                            : 'The vendor was unable to accept your order.',
                        style: GoogleFonts.manrope(
                          fontSize: 13,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Vendor Block
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.neutral, shape: BoxShape.circle),
                      child: const Icon(Icons.storefront, color: AppColors.primary),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(state.vendorName, style: AppTextStyles.labelLarge.copyWith(fontSize: 16)),
                          const SizedBox(height: 4),
                          Text('Pickup at Counter', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Items List
              Text('Items', style: AppTextStyles.headlineSmall.copyWith(fontSize: 18)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: state.items.map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: _buildItemRow('${item.quantity}x', item.name, item.totalPrice, note: item.instructions),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 24),

              // Charges Breakdown
              Text('Summary', style: AppTextStyles.headlineSmall.copyWith(fontSize: 18)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    _buildPricingRow('Subtotal', state.subtotal),
                    const SizedBox(height: 8),
                    _buildPricingRow('Platform Fee', state.platformFee),
                    const SizedBox(height: 8),
                    _buildPricingRow('Taxes', state.tax),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16.0),
                      child: Divider(height: 1),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total', style: AppTextStyles.headlineSmall.copyWith(fontSize: 18)),
                        Text('₹${state.grandTotal.toStringAsFixed(2)}', style: AppTextStyles.headlineSmall.copyWith(fontSize: 18)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
        
        // Footer Actions
        Container(
          padding: EdgeInsets.only(
            left: 16, right: 16, top: 16, bottom: MediaQuery.of(context).padding.bottom + 16
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (state.currentStatus == OrderStatus.placed) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _showEditSheet(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Edit Order'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _showCancelModal(context, ref),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Cancel Order'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              if (state.currentStatus != OrderStatus.completed &&
                  state.currentStatus != OrderStatus.cancelled &&
                  state.currentStatus != OrderStatus.rejected)
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop(); // Go back to tracker if it's in stack
                      } else {
                        context.pushReplacement('/orders/${widget.orderId}/track');
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: Text('Track Order', style: AppTextStyles.labelLarge.copyWith(color: Colors.white, fontSize: 16)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _showEditSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => EditOrderSheet(orderId: widget.orderId),
    );
  }

  void _showCancelModal(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (dialogContext) => CancelOrderModal(
        onConfirm: (reason) async {
          final success = await ref
              .read(orderTrackerProvider(widget.orderId).notifier)
              .cancelOrder(reason: reason);
          if (!context.mounted) return;
          if (success) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Order cancelled. Refund will be processed if applicable.'),
                backgroundColor: Colors.green,
              ),
            );
            context.go('/orders');
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Failed to cancel order. Please try again.'),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
      ),
    );
  }

  Widget _buildItemRow(String qty, String name, double price, {String? note}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(6)),
          child: Text(qty, style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade700)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: AppTextStyles.bodyLarge),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2.0),
                  child: Text(note, style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500, fontSize: 12)),
                )
            ],
          ),
        ),
        Text('₹${price.toStringAsFixed(2)}', style: AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.w600)),
      ],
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

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.placed: return Colors.blue;
      case OrderStatus.accepted: return Colors.indigo;
      case OrderStatus.preparing: return Colors.orange;
      case OrderStatus.ready: return AppColors.primary;
      case OrderStatus.completed: return AppColors.primary;
      case OrderStatus.cancelled: return Colors.red;
      case OrderStatus.rejected: return Colors.red;
    }
  }
}
