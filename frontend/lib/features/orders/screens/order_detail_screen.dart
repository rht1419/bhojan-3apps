import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bhojan_app_bar.dart';
import '../models/order_model.dart';
import '../providers/order_detail_provider.dart';
import '../providers/order_tracker_provider.dart';
import '../providers/orders_provider.dart';
import '../services/order_service.dart';
import '../widgets/cancel_order_modal.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(orderDetailProvider(widget.orderId));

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

  Widget _buildContent(BuildContext context, OrderDetail state, WidgetRef ref) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Order #${widget.orderId}',
                      style: AppTextStyles.headlineSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(state.status).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      _statusDisplayLabel(state.status),
                      style: AppTextStyles.labelMedium.copyWith(color: _getStatusColor(state.status)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                DateFormat('MMM dd, yyyy • h:mm a').format(state.placedAt),
                style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
              ),
              const SizedBox(height: 24),

              if (state.status == OrderStatus.rejected) ...[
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

              if (state.estimatedReadyAt != null &&
                  state.status != OrderStatus.placed &&
                  state.status != OrderStatus.cancelled &&
                  state.status != OrderStatus.rejected &&
                  state.status != OrderStatus.completed) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF2F4EE),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.green.shade100),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.deliveryType == DeliveryType.deskDelivery
                            ? 'ESTIMATED DELIVERY'
                            : 'ESTIMATED READY',
                        style: GoogleFonts.manrope(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.grey.shade600,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        DateFormat('h:mm a • EEE, MMM d')
                            .format(state.estimatedReadyAt!),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF004D2C),
                        ),
                      ),
                      if (state.etaMinutesRemaining != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          state.etaMinutesRemaining == 0
                              ? 'Ready now or very soon'
                              : 'About ${state.etaMinutesRemaining} min remaining',
                          style: GoogleFonts.manrope(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF004D2C),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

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
                      decoration: const BoxDecoration(color: AppColors.neutral, shape: BoxShape.circle),
                      child: const Icon(Icons.storefront, color: AppColors.primary),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.vendorName.isNotEmpty ? state.vendorName : 'Vendor',
                            style: AppTextStyles.labelLarge.copyWith(fontSize: 16),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pickup at ${state.vendorName.isNotEmpty ? state.vendorName : 'Counter'}',
                            style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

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
                      child: _buildItemRow(
                        '${item.quantity}x',
                        item.name.isNotEmpty ? item.name : 'Item',
                        item.subtotal,
                        note: item.notes,
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 24),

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
                    _buildPricingRow(
                      'Platform Fee',
                      (state.grandTotal - state.subtotal - state.tax)
                          .clamp(0.0, double.infinity)
                          .toDouble(),
                    ),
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
                        Text('₹${state.grandTotal.toStringAsFixed(2)}',
                            style: AppTextStyles.headlineSmall.copyWith(fontSize: 18)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
        Container(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(context).padding.bottom + 16,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -4)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Cancel only before kitchen starts (placed or accepted — not preparing+).
              if (_customerCanCancel(state.status)) ...[
                Row(
                  children: [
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
              if (state.status != OrderStatus.completed &&
                  state.status != OrderStatus.cancelled &&
                  state.status != OrderStatus.rejected)
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      context.push('/orders/${widget.orderId}/track');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: Text(
                      'Track Order',
                      style: AppTextStyles.labelLarge.copyWith(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  bool _customerCanCancel(OrderStatus status) {
    return status == OrderStatus.placed || status == OrderStatus.accepted;
  }

  void _showCancelModal(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (dialogCtx) => CancelOrderModal(
        onConfirm: (reason) async {
          try {
            await ref.read(orderServiceProvider).cancelOrder(widget.orderId, reason: reason);
            ref.invalidate(orderDetailProvider(widget.orderId));
            ref.invalidate(ordersProvider);
            ref.invalidate(orderTrackerProvider(widget.orderId));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Order cancelled')),
            );
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Could not cancel order: $e')),
              );
            }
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

  String _statusDisplayLabel(OrderStatus status) {
    switch (status) {
      case OrderStatus.placed:
        return 'Placed';
      case OrderStatus.accepted:
        return 'Accepted';
      case OrderStatus.preparing:
        return 'Preparing';
      case OrderStatus.ready:
        return 'Ready';
      case OrderStatus.completed:
        return 'Completed';
      case OrderStatus.cancelled:
        return 'Cancelled';
      case OrderStatus.rejected:
        return 'Rejected';
    }
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.placed:
        return Colors.blue;
      case OrderStatus.accepted:
        return Colors.indigo;
      case OrderStatus.preparing:
        return Colors.orange;
      case OrderStatus.ready:
        return AppColors.primary;
      case OrderStatus.completed:
        return AppColors.primary;
      case OrderStatus.cancelled:
        return Colors.red;
      case OrderStatus.rejected:
        return Colors.red;
    }
  }
}
