import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/ops_app_bar.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';
import '../../../core/widgets/confirm_action_dialog.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/widgets/reject_order_modal.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/widgets/vendor_edit_order_sheet.dart';
import '../models/vendor_order_model.dart';
import '../models/vendor_order_item.dart';
import '../providers/vendor_orders_provider.dart';

class VendorOrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;

  const VendorOrderDetailScreen({super.key, required this.orderId});

  @override
  ConsumerState<VendorOrderDetailScreen> createState() => _VendorOrderDetailScreenState();
}

class _VendorOrderDetailScreenState extends ConsumerState<VendorOrderDetailScreen> {
  final TextEditingController _etaController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(vendorOrdersProvider.notifier).refreshOrderById(widget.orderId);
    });
  }

  @override
  void dispose() {
    _etaController.dispose();
    super.dispose();
  }

  void _showRefundSnackbar(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Order rejected. Refund initiated to customer.'),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showComingSoon(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleReject(BuildContext context, String orderId) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RejectOrderModal(
        onConfirm: (reason) async {
          final ok = await ref
              .read(vendorOrdersProvider.notifier)
              .rejectOrderWithFeedback(orderId, reason: reason);
          if (mounted) {
            if (ok) {
              _showRefundSnackbar(context);
              context.pop();
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Failed to reject order. Please try again.'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _handleCancel(BuildContext context, String orderId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => const ConfirmActionDialog(
        title: 'Cancel Order?',
        content: 'Are you sure you want to cancel this active order? A refund will be issued.',
        confirmLabel: 'Cancel Order',
        confirmColor: Colors.red,
      ),
    );

    if (confirm == true && mounted) {
      // For now, map cancel to reject state
      ref.read(vendorOrdersProvider.notifier).rejectOrder(
        orderId,
        reason: 'Cancelled by vendor',
      );
      _showRefundSnackbar(context);
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(vendorOrdersProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: OpsAppBar(
        title: 'Order #${widget.orderId}',
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: stateAsync.when(
        data: (state) {
          final orderIndex = state.orders.indexWhere((o) => o.id == widget.orderId);
          if (orderIndex == -1) {
            return const Center(child: Text('Order not found'));
          }
          final order = state.orders[orderIndex];

          final items = order.items;
          final subtotal = order.subtotal > 0 ? order.subtotal : items.fold(0.0, (sum, i) => sum + i.lineTotal);
          final taxes = order.taxes > 0 ? order.taxes : subtotal * 0.05;
          final isDelivery = order.deliveryType != 'DINE_IN' && order.deliveryType != 'TAKEAWAY';
          final deliveryFee = isDelivery ? (order.deliveryFee > 0 ? order.deliveryFee : 40.0) : 0.0;
          final total = subtotal + taxes + deliveryFee;

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildHeaderBlock(order),
                    const SizedBox(height: 16),
                    _buildTimelineStepper(order.status),
                    const SizedBox(height: 16),
                    _buildCustomerContextCard(order),
                    const SizedBox(height: 16),
                    _buildItemsTable(items),
                    const SizedBox(height: 16),
                    _buildChargesSummary(subtotal, taxes, deliveryFee, total),
                  ],
                ),
              ),
              _buildContextualActionPanel(context, order),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  Widget _buildHeaderBlock(VendorOrderModel order) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('#${order.id}', style: GoogleFonts.plusJakartaSans(fontSize: 24, fontWeight: FontWeight.w800)),
              StatusChip(status: order.status),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Created: ${order.timeElapsed} ago', style: GoogleFonts.manrope(color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
              Text(order.orderType, style: GoogleFonts.manrope(color: Colors.grey.shade600, fontWeight: FontWeight.w700)),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildCustomerContextCard(VendorOrderModel order) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.person, size: 20, color: Colors.orange.shade800),
              const SizedBox(width: 8),
              Text(order.customerName, style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.orange.shade900)),
            ],
          ),
          const SizedBox(height: 12),
          if (order.dietaryTags.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              children: order.dietaryTags.map((tag) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.orange.shade300),
                ),
                child: Text(tag, style: GoogleFonts.manrope(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.orange.shade800)),
              )).toList(),
            ),
            const SizedBox(height: 12),
          ],
          if (order.specialNotes != null && order.specialNotes!.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.note_alt_outlined, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order.specialNotes!,
                      style: GoogleFonts.manrope(fontSize: 13, color: Colors.grey.shade800),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildItemsTable(List<VendorOrderItem> items) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Items', style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w700)),
          const Divider(height: 24),
          ...items.map((item) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(4)),
                  child: Text('${item.quantity}x', style: GoogleFonts.manrope(fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 14)),
                      if (item.variant != null)
                        Text(item.variant!, style: GoogleFonts.manrope(fontSize: 12, color: Colors.grey.shade600)),
                      if (item.addons.isNotEmpty)
                        Text('+ ${item.addons.join(', ')}', style: GoogleFonts.manrope(fontSize: 12, color: Colors.grey.shade600)),
                      if (item.notes != null && item.notes!.isNotEmpty)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.note_alt_outlined, size: 12, color: Colors.orange.shade700),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                item.notes!,
                                style: GoogleFonts.manrope(fontSize: 12, color: Colors.orange.shade800, fontStyle: FontStyle.italic),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                Text('₹${item.lineTotal.toStringAsFixed(0)}', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildChargesSummary(double subtotal, double taxes, double deliveryFee, double total) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Charges', style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w700)),
          const Divider(height: 24),
          _buildChargeRow('Subtotal', subtotal),
          const SizedBox(height: 8),
          _buildChargeRow('Taxes', taxes),
          const SizedBox(height: 8),
          if (deliveryFee > 0) _buildChargeRow('Delivery Fee', deliveryFee),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total', style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w800)),
              Text('₹${total.toStringAsFixed(2)}', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF004D2C))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChargeRow(String label, double amount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: GoogleFonts.manrope(color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
        Text('₹${amount.toStringAsFixed(2)}', style: GoogleFonts.manrope(fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildTimelineStepper(OpsOrderStatus currentStatus) {
    final stages = [OpsOrderStatus.placed, OpsOrderStatus.accepted, OpsOrderStatus.preparing, OpsOrderStatus.ready, OpsOrderStatus.completed];
    if (currentStatus == OpsOrderStatus.rejected || currentStatus == OpsOrderStatus.cancelled) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.red.shade200)),
        child: Row(
          children: [
            Icon(Icons.cancel, color: Colors.red.shade700),
            const SizedBox(width: 8),
            Text('Order ${currentStatus.name}', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, color: Colors.red.shade800)),
          ],
        ),
      );
    }

    int currentIndex = stages.indexOf(currentStatus);
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Timeline', style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(stages.length, (index) {
              bool isCompleted = index <= currentIndex;
              bool isActive = index == currentIndex;
              
              return Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isCompleted ? Colors.blue.shade600 : Colors.grey.shade200,
                        shape: BoxShape.circle,
                        border: isActive ? Border.all(color: Colors.blue.shade200, width: 4) : null,
                      ),
                      child: isCompleted ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
                    ),
                    if (index < stages.length - 1)
                      Expanded(
                        child: Container(
                          height: 2,
                          color: isCompleted ? Colors.blue.shade600 : Colors.grey.shade200,
                        ),
                      ),
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: stages.map((s) => Expanded(
              child: Text(
                s.name.capitalize(),
                style: GoogleFonts.manrope(fontSize: 10, fontWeight: s == currentStatus ? FontWeight.w800 : FontWeight.w600, color: s == currentStatus ? Colors.blue.shade700 : Colors.grey.shade500),
              ),
            )).toList(),
          )
        ],
      ),
    );
  }

  Widget _buildContextualActionPanel(BuildContext context, VendorOrderModel order) {
    if (order.status == OpsOrderStatus.completed || order.status == OpsOrderStatus.rejected || order.status == OpsOrderStatus.cancelled) {
      return const SizedBox.shrink(); // No actions for terminal states
    }

    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom, left: 16, right: 16, top: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (order.status == OpsOrderStatus.placed) ...[
            Row(
              children: [
                Expanded(
                  flex: 1,
                  child: TextField(
                    controller: _etaController..text = order.eta,
                    decoration: InputDecoration(
                      labelText: 'ETA',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () {
                      final etaRaw = _etaController.text.trim();
                      final parsedEta = int.tryParse(
                        etaRaw.replaceAll(RegExp(r'[^0-9]'), ''),
                      );
                      final etaMins = (parsedEta != null && parsedEta > 0) ? parsedEta : 15;
                      ref.read(vendorOrdersProvider.notifier).acceptOrder(
                            order.id,
                            etaMins: etaMins,
                          );
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                    child: Text('Accept Order', style: GoogleFonts.manrope(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => _handleReject(context, order.id),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: Text('Reject Order', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
              ),
            ),
          ] else ...[
            Row(
              children: [
                if (order.status == OpsOrderStatus.accepted || order.status == OpsOrderStatus.preparing)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        useRootNavigator: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => VendorEditOrderSheet(
                          orderId: order.id,
                          items: order.items,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                      child: Text('Edit Order', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _handleCancel(context, order.id),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                    child: Text('Cancel', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (order.status == OpsOrderStatus.accepted)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => ref.read(vendorOrdersProvider.notifier).startPreparing(order.id),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade700, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                  child: Text('Start Preparing', style: GoogleFonts.manrope(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
            if (order.status == OpsOrderStatus.preparing)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => ref.read(vendorOrdersProvider.notifier).markReady(order.id),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade600, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                  child: Text('Mark Ready', style: GoogleFonts.manrope(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
            if (order.status == OpsOrderStatus.ready)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => ref.read(vendorOrdersProvider.notifier).completeOrder(order.id),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.grey.shade800, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                  child: Text('Complete Order', style: GoogleFonts.manrope(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return this;
    return "${this[0].toUpperCase()}${substring(1)}";
  }
}
