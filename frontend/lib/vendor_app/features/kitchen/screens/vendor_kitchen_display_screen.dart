import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:bhojan_frontend/features/orders/utils/order_display_utils.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_model.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/providers/vendor_orders_provider.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';

class VendorKitchenDisplayScreen extends ConsumerStatefulWidget {
  const VendorKitchenDisplayScreen({super.key});

  @override
  ConsumerState<VendorKitchenDisplayScreen> createState() =>
      _VendorKitchenDisplayScreenState();
}

class _VendorKitchenDisplayScreenState
    extends ConsumerState<VendorKitchenDisplayScreen> {
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _advance(String orderId) {
    final notifier = ref.read(vendorOrdersProvider.notifier);
    final error = notifier.advanceOrder(orderId);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating),
      );
    }
  }

  String _fmtTime(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    final suffix = dt.hour < 12 ? 'AM' : 'PM';
    return '$h:$m:$s $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(vendorOrdersProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: stateAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: Colors.white)),
        error: (e, _) => Center(child: Text('Error: $e', style: const TextStyle(color: Colors.white))),
        data: (state) {
          final accepted = state.orders
              .where((o) => o.status == OpsOrderStatus.accepted)
              .toList()
              ..sort((a, b) =>
                  a.isPriority == b.isPriority ? 0 : (a.isPriority ? -1 : 1));
          final preparing = state.orders
              .where((o) => o.status == OpsOrderStatus.preparing)
              .toList()
              ..sort((a, b) =>
                  a.isPriority == b.isPriority ? 0 : (a.isPriority ? -1 : 1));
          final ready = state.orders
              .where((o) => o.status == OpsOrderStatus.ready)
              .toList()
              ..sort((a, b) =>
                  a.isPriority == b.isPriority ? 0 : (a.isPriority ? -1 : 1));

          return Column(
            children: [
              // ── Top bar ──────────────────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                color: const Color(0xFF1E293B),
                child: Row(
                  children: [
                    const Icon(Icons.restaurant_menu, color: Colors.white70, size: 20),
                    const SizedBox(width: 10),
                    Text('Kitchen Display',
                        style: GoogleFonts.plusJakartaSans(
                            color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                    const Spacer(),
                    Text(_fmtTime(_now),
                        style: GoogleFonts.robotoMono(
                            color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 20),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white30),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(children: [
                          const Icon(Icons.fullscreen_exit, color: Colors.white70, size: 16),
                          const SizedBox(width: 6),
                          Text('Exit', style: GoogleFonts.manrope(color: Colors.white70, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),

              // ── 3 columns ────────────────────────────────────────
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDisplayColumn(
                      ref,
                      'ACCEPTED', accepted,
                      const Color(0xFF6366F1), const Color(0xFF1E1B4B),
                      'Start Preparing',
                    ),
                    _buildDisplayColumn(
                      ref,
                      'PREPARING', preparing,
                      const Color(0xFFF97316), const Color(0xFF431407),
                      'Mark Ready',
                    ),
                    _buildDisplayColumn(
                      ref,
                      'READY', ready,
                      const Color(0xFF22C55E), const Color(0xFF052E16),
                      'Complete',
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDisplayColumn(
    WidgetRef ref,
    String title,
    List<VendorOrderModel> orders,
    Color accentColor,
    Color headerBg,
    String actionLabel,
  ) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accentColor.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            // Column header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: headerBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                border: Border(bottom: BorderSide(color: accentColor.withValues(alpha: 0.4))),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(title,
                      style: GoogleFonts.plusJakartaSans(
                          color: accentColor, fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 1.5)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(orders.length.toString(),
                        style: GoogleFonts.manrope(
                            color: accentColor, fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                ],
              ),
            ),

            // Order cards
            Expanded(
              child: orders.isEmpty
                  ? Center(
                      child: Text('No orders',
                          style: GoogleFonts.manrope(color: Colors.white24, fontSize: 14)),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(10),
                      itemCount: orders.length,
                      itemBuilder: (context, i) => _buildDisplayCard(
                          ref, orders[i], accentColor, actionLabel),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDisplayCard(
    WidgetRef ref,
    VendorOrderModel order,
    Color accentColor,
    String actionLabel,
  ) {
    final bool isUrgent = order.eta.endsWith('m') &&
        (int.tryParse(order.eta.replaceAll('m', '')) ?? 99) < 5;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(color: accentColor, width: 4),
          top: BorderSide(color: accentColor.withValues(alpha: 0.2)),
          right: BorderSide(color: accentColor.withValues(alpha: 0.2)),
          bottom: BorderSide(color: accentColor.withValues(alpha: 0.2)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order number + ETA
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  shortOrderDisplay(order.orderNumber, orderId: order.id),
                  style: GoogleFonts.plusJakartaSans(
                      color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isUrgent ? Colors.red.shade900 : const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: isUrgent ? Colors.red.shade600 : Colors.white12),
                      ),
                      child: Text(
                        'ETA ${order.eta}',
                        style: GoogleFonts.robotoMono(
                            color: isUrgent ? Colors.red.shade300 : Colors.white54,
                            fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (order.isPriority) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.red.shade700,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.bolt, color: Colors.white, size: 12),
                            const SizedBox(width: 2),
                            Text(
                              'RUSH',
                              style: GoogleFonts.manrope(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Items list
            if (order.items.isNotEmpty)
              ...order.items.take(5).map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('${item.quantity}',
                            style: GoogleFonts.manrope(
                                color: accentColor, fontWeight: FontWeight.w800, fontSize: 12)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(item.name,
                            style: GoogleFonts.manrope(
                                color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      if (item.variant != null && item.variant!.isNotEmpty)
                        Text('· ${item.variant}',
                            style: GoogleFonts.manrope(color: Colors.white38, fontSize: 11)),
                    ]),
                  ))
            else
              Text('${order.itemsCount} item(s)',
                  style: GoogleFonts.manrope(color: Colors.white54, fontSize: 13)),

            if (order.items.length > 5)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('+${order.items.length - 5} more',
                    style: GoogleFonts.manrope(color: Colors.white38, fontSize: 11)),
              ),

            if (order.specialNotes != null && order.specialNotes!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.note_alt_outlined, size: 12, color: Colors.orange.shade400),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(order.specialNotes!,
                      style: GoogleFonts.manrope(
                          color: Colors.orange.shade300, fontSize: 11, fontStyle: FontStyle.italic),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ]),
            ],

            const SizedBox(height: 10),

            // Advance button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => _advance(order.id),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.arrow_forward_rounded, size: 15, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(actionLabel,
                      style: GoogleFonts.manrope(
                          fontWeight: FontWeight.w800, color: Colors.white, fontSize: 13)),
                ]),
              ),
            ),
            if (!order.isPriority) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    ref.read(vendorOrdersProvider.notifier).setRushFlag(order.id);
                  },
                  icon: const Icon(Icons.bolt, size: 13, color: Colors.redAccent),
                  label: Text(
                    'Rush',
                    style: GoogleFonts.manrope(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.redAccent,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.redAccent),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                    backgroundColor: Colors.red.withValues(alpha: 0.07),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
