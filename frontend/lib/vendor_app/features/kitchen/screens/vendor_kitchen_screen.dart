import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:bhojan_frontend/vendor_app/core/widgets/ops_app_bar.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/realtime_connection_banner.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_model.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/providers/vendor_orders_provider.dart';
import 'package:bhojan_frontend/features/orders/utils/order_display_utils.dart';
import 'package:bhojan_frontend/vendor_app/features/kitchen/widgets/kitchen_ticket_card.dart';

class VendorKitchenScreen extends ConsumerStatefulWidget {
  final String? filterItem;
  const VendorKitchenScreen({super.key, this.filterItem});

  @override
  ConsumerState<VendorKitchenScreen> createState() => _VendorKitchenScreenState();
}

class _VendorKitchenScreenState extends ConsumerState<VendorKitchenScreen> {
  void _advanceWithUndo(BuildContext context, VendorOrderModel order) {
    final notifier = ref.read(vendorOrdersProvider.notifier);
    final error = notifier.advanceOrder(order.id);
    
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: Colors.red.shade600,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Order ${shortOrderDisplay(order.orderNumber, orderId: order.id)} advanced'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'UNDO',
          textColor: Colors.yellow,
          onPressed: () {
            notifier.undoLastAction();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(vendorOrdersProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: OpsAppBar(
        title: widget.filterItem != null ? 'Kitchen: ${widget.filterItem}' : 'Kitchen Board',
        actions: [
          if (widget.filterItem != null)
            TextButton(
              onPressed: () => context.go('/vendor/kitchen'),
              child: const Text('Clear', style: TextStyle(color: Colors.white)),
            ),
          IconButton(
            icon: const Icon(Icons.tv_outlined, color: Colors.white),
            tooltip: 'Display Mode',
            onPressed: () => context.push('/vendor/kitchen/display'),
          ),
        ],
      ),
      body: stateAsync.when(
        data: (state) {
          var filteredOrders = state.orders;
          if (widget.filterItem != null) {
            filteredOrders = state.orders.where((o) => 
              o.items.any((item) => item.name == widget.filterItem)
            ).toList();
          }

          final accepted = filteredOrders
              .where((o) => o.status == OpsOrderStatus.accepted)
              .toList()
              ..sort((a, b) =>
                  a.isPriority == b.isPriority ? 0 : (a.isPriority ? -1 : 1));
          final preparing = filteredOrders
              .where((o) => o.status == OpsOrderStatus.preparing)
              .toList()
              ..sort((a, b) =>
                  a.isPriority == b.isPriority ? 0 : (a.isPriority ? -1 : 1));
          final ready = filteredOrders
              .where((o) => o.status == OpsOrderStatus.ready)
              .toList()
              ..sort((a, b) =>
                  a.isPriority == b.isPriority ? 0 : (a.isPriority ? -1 : 1));

          final placed = state.orders
              .where((o) => o.status == OpsOrderStatus.placed)
              .length;

          return Column(
            children: [
              RealtimeConnectionBanner(status: state.connectionStatus),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _kitchenStatChip('Placed', placed, Colors.blue.shade700, Colors.blue.shade50),
                    _kitchenStatChip('Accepted', accepted.length, Colors.indigo.shade700, Colors.indigo.shade50),
                    _kitchenStatChip('Preparing', preparing.length, Colors.orange.shade800, Colors.orange.shade50),
                    _kitchenStatChip('Ready', ready.length, Colors.green.shade800, Colors.green.shade50),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildColumn(
                        'Accepted',
                        'Vendor accepted — start cooking',
                        accepted,
                        Colors.indigo.shade100,
                        (order) => _advanceWithUndo(context, order),
                        'Start Preparing',
                        Colors.indigo,
                      ),
                    ),
                    Expanded(
                      child: _buildColumn(
                        'Preparing',
                        'In the kitchen now',
                        preparing,
                        Colors.orange.shade100,
                        (order) => _advanceWithUndo(context, order),
                        'Mark Ready',
                        Colors.orange.shade700,
                      ),
                    ),
                    Expanded(
                      child: _buildColumn(
                        'Ready',
                        'Waiting for pickup / serve',
                        ready,
                        Colors.green.shade100,
                        (order) => _advanceWithUndo(context, order),
                        'Complete',
                        Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  Widget _kitchenStatChip(String label, int count, Color fg, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: GoogleFonts.manrope(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
            child: Text('$count', style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
          ),
        ],
      ),
    );
  }

  Widget _buildColumn(
    String title,
    String subtitle,
    List<VendorOrderModel> orders,
    Color headerColor,
    void Function(VendorOrderModel) onAction,
    String actionLabel,
    Color actionColor,
  ) {
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 16, left: 16, right: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          // Column Header
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: headerColor,
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: GoogleFonts.manrope(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.black.withValues(alpha: 0.55)),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: Text(orders.length.toString(), style: GoogleFonts.manrope(fontWeight: FontWeight.w800)),
                )
              ],
            ),
          ),
          // Column Content
          Expanded(
            child: orders.isEmpty
                ? Center(
                    child: Text('No orders', style: GoogleFonts.manrope(color: Colors.grey.shade500)),
                  )
                : Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: orders
                          .map(
                            (order) => KitchenTicketCard(
                              key: ValueKey(order.id),
                              order: order,
                              primaryActionLabel: actionLabel,
                              primaryActionColor: actionColor,
                              onPrimaryAction: () => onAction(order),
                              onTap: () => context.push('/vendor/orders/${order.id}'),
                              onRushFlag: () =>
                                  ref.read(vendorOrdersProvider.notifier).setRushFlag(order.id),
                            ),
                          )
                          .toList(),
                    ),
                  ),
          )
        ],
      ),
    );
  }
}
