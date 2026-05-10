import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bhojan_app_bar.dart';
import '../providers/recurring_orders_provider.dart';

class RecurringOrderDetailScreen extends ConsumerWidget {
  final String orderId;

  const RecurringOrderDetailScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(recurringOrdersProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F6),
      appBar: const BhojanAppBar(title: 'Setup Details'),
      body: ordersAsync.when(
        data: (orders) {
          final order = orders.firstWhere((o) => o.id == orderId);
          return _buildContent(context, ref, order);
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }

  Widget _buildContent(BuildContext context, WidgetRef ref, RecurringOrder order) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // --- Status Banner ---
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: order.isActive ? const Color(0xFFD1FAE5) : Colors.red.shade50,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(
                order.isActive ? Icons.check_circle : Icons.cancel,
                color: order.isActive ? const Color(0xFF059669) : Colors.red,
              ),
              const SizedBox(width: 12),
              Text(
                order.isActive ? 'This schedule is active' : 'This schedule is cancelled',
                style: AppTextStyles.labelLarge.copyWith(
                  color: order.isActive ? const Color(0xFF059669) : Colors.red,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // --- Vendor Info ---
        _buildSectionTitle('Vendor'),
        const SizedBox(height: 12),
        _buildInfoCard([
          _buildInfoRow(
            Icons.storefront,
            'Name',
            order.vendorName.trim().isEmpty ? '—' : order.vendorName,
          ),
        ]),
        const SizedBox(height: 24),

        // --- Items ---
        _buildSectionTitle('Items'),
        const SizedBox(height: 12),
        _buildInfoCard(_buildItemRows(order)),
        const SizedBox(height: 24),

        // --- Schedule ---
        _buildSectionTitle('Schedule'),
        const SizedBox(height: 12),
        _buildInfoCard([
          _buildInfoRow(Icons.repeat, 'Frequency', order.frequency),
          const Divider(height: 24),
          _buildInfoRow(
            Icons.access_time,
            'Pickup Time',
            RecurringOrder.formatPickupTime(order.nextOrderAt),
          ),
          const Divider(height: 24),
          _buildInfoRow(Icons.calendar_today_outlined, 'Next Run', order.nextRun),
        ]),

        const SizedBox(height: 40),
        
        if (order.isActive)
          SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton(
              onPressed: () => _showCancelDialog(context, ref, order),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text('Cancel Recurring Order', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Text(label, style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600)),
        const Spacer(),
        Text(value, style: AppTextStyles.labelLarge),
      ],
    );
  }

  List<Widget> _buildItemRows(RecurringOrder order) {
    if (order.cartLines.isEmpty) {
      return [
        Text(
          'Item names may appear as “Menu item” until the next order is placed. '
          'Quantities match what you saved for this schedule.',
          style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600, height: 1.45),
        ),
      ];
    }
    final out = <Widget>[];
    for (var i = 0; i < order.cartLines.length; i++) {
      final line = order.cartLines[i];
      if (i > 0) out.add(const Divider(height: 24));
      out.add(_buildItemRow(
        '${line.quantity}×',
        line.label,
        line.priceLabel ?? '—',
      ));
    }
    return out;
  }

  Widget _buildItemRow(String qty, String name, String price) {
    return Row(
      children: [
        Text(qty, style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary)),
        const SizedBox(width: 12),
        Expanded(child: Text(name, style: AppTextStyles.bodyLarge)),
        Text(price, style: AppTextStyles.labelLarge),
      ],
    );
  }

  void _showCancelDialog(BuildContext context, WidgetRef ref, RecurringOrder order) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Recurring Order?'),
        content: Text('Are you sure you want to stop this recurring order for ${order.vendorName}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('No, Keep It')),
          TextButton(
            onPressed: () {
              ref.read(recurringOrdersProvider.notifier).cancel(order.id);
              Navigator.pop(context);
            },
            child: const Text('Yes, Cancel', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
