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
import '../utils/order_display_utils.dart';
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
        data: (detail) => _buildContent(context, detail, ref),
        loading: () =>
            const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        error: (_, __) =>
            const Center(child: Text('Could not load order details')),
      ),
    );
  }

  Widget _buildContent(BuildContext context, OrderDetail detail, WidgetRef ref) {
    final paymentBanner = _buildPaymentBanner(detail);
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
                      shortOrderDisplay(detail.orderNumber, orderId: detail.orderId),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(detail.status)
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      _statusDisplayLabel(detail.status),
                      style: AppTextStyles.labelMedium
                          .copyWith(color: _getStatusColor(detail.status)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (paymentBanner != null) ...[
                paymentBanner,
                const SizedBox(height: 16),
              ],
              if (detail.status == OrderStatus.rejected) ...[
                _rejectedBanner(detail),
                const SizedBox(height: 16),
              ],
              if (detail.estimatedReadyAt != null &&
                  detail.status != OrderStatus.placed &&
                  detail.status != OrderStatus.cancelled &&
                  detail.status != OrderStatus.rejected &&
                  detail.status != OrderStatus.completed) ...[
                _etaBanner(detail),
                const SizedBox(height: 16),
              ],
              _detailedBillCard(detail),
              const SizedBox(height: 16),
              _paymentInfoCard(detail),
              const SizedBox(height: 24),
            ],
          ),
        ),
        _bottomActions(context, detail, ref),
      ],
    );
  }

  Widget? _buildPaymentBanner(OrderDetail d) {
    final ps = d.paymentStatus.toUpperCase();
    final pm = d.paymentMethod.toUpperCase();

    if (ps == 'FAILED') {
      return _statusMessageCard(
        title: 'Payment Failed',
        body:
            'Your payment could not be completed. If any amount has been debited, it will be refunded within 5–7 working days.',
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(Icons.credit_card, size: 36, color: Colors.red.shade400),
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Color(0xFFEDE7F6),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.close, size: 14, color: Colors.deepPurple.shade400),
              ),
            ),
          ],
        ),
        borderColor: Colors.red.shade200,
        backgroundColor: Colors.red.shade50,
        titleColor: Colors.red.shade900,
      );
    }
    if (ps == 'REFUNDED' || ps == 'PARTIALLY_REFUNDED') {
      return _statusMessageCard(
        title: ps == 'REFUNDED' ? 'Refunded' : 'Partially refunded',
        body: ps == 'REFUNDED'
            ? 'This order has been fully refunded to your original payment method or wallet.'
            : 'A partial refund has been processed for this order.',
        leading: Icon(Icons.account_balance_wallet_outlined,
            size: 36, color: Colors.blue.shade600),
        borderColor: Colors.blue.shade100,
        backgroundColor: Colors.blue.shade50,
        titleColor: Colors.blue.shade900,
      );
    }
    if (ps == 'PAID') {
      return _statusMessageCard(
        title: 'Payment received',
        body: 'Your payment for this order was successful.',
        leading: Icon(Icons.check_circle_outline, size: 36, color: Colors.green.shade600),
        borderColor: Colors.green.shade200,
        backgroundColor: Colors.green.shade50,
        titleColor: const Color(0xFF1B4332),
      );
    }
    if (ps == 'PENDING' && pm != 'CASH') {
      return _statusMessageCard(
        title: 'Payment pending',
        body:
            'Complete your payment to confirm this order. If you already paid, status will update shortly.',
        leading: Icon(Icons.schedule, size: 36, color: Colors.amber.shade800),
        borderColor: Colors.amber.shade200,
        backgroundColor: Colors.amber.shade50,
        titleColor: Colors.amber.shade900,
      );
    }
    return null;
  }

  Widget _statusMessageCard({
    required String title,
    required String body,
    required Widget leading,
    required Color borderColor,
    required Color backgroundColor,
    required Color titleColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  body,
                  style: GoogleFonts.manrope(
                    fontSize: 13,
                    height: 1.35,
                    color: titleColor.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rejectedBanner(OrderDetail detail) {
    return Container(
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
            detail.rejectionReason != null
                ? 'Reason: ${detail.rejectionReason}'
                : 'The vendor was unable to accept your order.',
            style: GoogleFonts.manrope(
              fontSize: 13,
              color: Colors.red.shade700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _etaBanner(OrderDetail detail) {
    return Container(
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
            detail.deliveryType == DeliveryType.deskDelivery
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
            DateFormat('h:mm a • EEE, MMM d').format(detail.estimatedReadyAt!),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF004D2C),
            ),
          ),
          if (detail.etaMinutesRemaining != null) ...[
            const SizedBox(height: 6),
            Text(
              detail.etaMinutesRemaining == 0
                  ? 'Ready now or very soon'
                  : 'About ${detail.etaMinutesRemaining} min remaining',
              style: GoogleFonts.manrope(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF004D2C),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailedBillCard(OrderDetail detail) {
    final shortRef =
        shortOrderDisplay(detail.orderNumber, orderId: detail.orderId);
    final platformFee = (detail.grandTotal - detail.subtotal - detail.tax)
        .clamp(0.0, double.infinity);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Detailed Bill',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Flexible(
                child: Text(
                  formatBillTimestamp(detail.placedAt),
                  textAlign: TextAlign.end,
                  style: GoogleFonts.manrope(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: AppColors.billingAccent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order ID',
                        style: GoogleFonts.manrope(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        shortRef,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        deliveryTypeDisplayLabel(detail.deliveryType),
                        style: GoogleFonts.manrope(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.storefront_outlined, size: 18, color: Colors.grey.shade600),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  detail.vendorName.isNotEmpty ? detail.vendorName : 'Vendor',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 8),
          _billTableHeader(),
          const SizedBox(height: 8),
          ...detail.items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _billItemRow(
                  item.name.isNotEmpty ? item.name : 'Item',
                  item.quantity,
                  item.subtotal,
                ),
              )),
          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 12),
          _billSummaryRow('Item total', detail.subtotal, boldLabel: false),
          if (platformFee > 0.009) ...[
            const SizedBox(height: 8),
            _billSummaryRow('Platform fee', platformFee, boldLabel: false),
          ],
          if (detail.tax > 0.009) ...[
            const SizedBox(height: 8),
            _billSummaryRow('Taxes & charges', detail.tax, boldLabel: false),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total bill',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                '₹${detail.grandTotal.toStringAsFixed(2)}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.billingAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 16, color: Colors.amber.shade800),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Inclusive of taxes & charges',
                  style: GoogleFonts.manrope(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _billTableHeader() {
    final s = GoogleFonts.manrope(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: Colors.grey.shade600,
    );
    return Row(
      children: [
        Expanded(child: Text('Item', style: s)),
        SizedBox(
          width: 44,
          child: Text('Qty.', style: s, textAlign: TextAlign.center),
        ),
        SizedBox(
          width: 72,
          child: Text('Price', style: s, textAlign: TextAlign.end),
        ),
      ],
    );
  }

  Widget _billItemRow(String name, int qty, double lineTotal) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            name,
            style: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              height: 1.25,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            'x$qty',
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
              fontSize: 13,
              color: Colors.grey.shade700,
            ),
          ),
        ),
        SizedBox(
          width: 72,
          child: Text(
            '₹${lineTotal.toStringAsFixed(2)}',
            textAlign: TextAlign.end,
            style: GoogleFonts.manrope(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _billSummaryRow(String label, double amount, {required bool boldLabel}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.manrope(
            fontSize: 14,
            fontWeight: boldLabel ? FontWeight.w800 : FontWeight.w600,
            color: Colors.grey.shade800,
          ),
        ),
        Text(
          '₹${amount.toStringAsFixed(2)}',
          style: GoogleFonts.manrope(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade800,
          ),
        ),
      ],
    );
  }

  Widget _paymentInfoCard(OrderDetail detail) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Payment Info',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          _paymentInfoLine('Method', paymentMethodDisplayLabel(detail.paymentMethod)),
          const SizedBox(height: 8),
          _paymentInfoLine('Status', _paymentStatusLabel(detail.paymentStatus)),
        ],
      ),
    );
  }

  Widget _paymentInfoLine(String k, String v) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 88,
          child: Text(
            k,
            style: GoogleFonts.manrope(
              fontSize: 13,
              color: Colors.grey.shade600,
            ),
          ),
        ),
        Expanded(
          child: Text(
            v,
            style: GoogleFonts.manrope(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  String _paymentStatusLabel(String raw) {
    switch (raw.toUpperCase()) {
      case 'PAID':
        return 'Paid';
      case 'PENDING':
        return 'Pending';
      case 'FAILED':
        return 'Failed';
      case 'REFUNDED':
        return 'Refunded';
      case 'PARTIALLY_REFUNDED':
        return 'Partially refunded';
      default:
        return raw.replaceAll('_', ' ').toLowerCase();
    }
  }

  Widget _bottomActions(BuildContext context, OrderDetail detail, WidgetRef ref) {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_customerCanCancel(detail.status)) ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _showCancelModal(context, ref),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Cancel Order'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (detail.status != OrderStatus.completed &&
              detail.status != OrderStatus.cancelled &&
              detail.status != OrderStatus.rejected)
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  context.push('/orders/${widget.orderId}/track');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Track Order',
                  style: AppTextStyles.labelLarge
                      .copyWith(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
        ],
      ),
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
            await ref
                .read(orderServiceProvider)
                .cancelOrder(widget.orderId, reason: reason);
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
