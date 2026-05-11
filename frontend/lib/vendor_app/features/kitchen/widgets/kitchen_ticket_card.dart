import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:bhojan_frontend/features/orders/utils/order_display_utils.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_model.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';

class KitchenTicketCard extends StatelessWidget {
  final VendorOrderModel order;
  final VoidCallback? onPrimaryAction;
  final VoidCallback? onTap;
  final VoidCallback? onRushFlag;
  final bool showRushButton;
  final String primaryActionLabel;
  final Color primaryActionColor;

  const KitchenTicketCard({
    super.key,
    required this.order,
    this.onPrimaryAction,
    this.onTap,
    this.onRushFlag,
    this.showRushButton = true,
    required this.primaryActionLabel,
    required this.primaryActionColor,
  });

  Color _accent(OpsOrderStatus s) {
    switch (s) {
      case OpsOrderStatus.accepted: return Colors.indigo.shade400;
      case OpsOrderStatus.preparing: return Colors.orange.shade600;
      case OpsOrderStatus.ready: return Colors.green.shade600;
      default: return Colors.grey.shade400;
    }
  }

  Color _bg(OpsOrderStatus s) {
    switch (s) {
      case OpsOrderStatus.accepted: return Colors.indigo.shade50;
      case OpsOrderStatus.preparing: return Colors.orange.shade50;
      case OpsOrderStatus.ready: return Colors.green.shade50;
      default: return Colors.white;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accent(order.status);
    final bg = _bg(order.status);
    const textDark = Color(0xFF1B2B28);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        color: bg,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order number + ETA
            Row(
              children: [
                Expanded(
                  child: Text(
                    shortOrderDisplay(order.orderNumber, orderId: order.id),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: textDark,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'ETA ${order.eta}',
                    style: GoogleFonts.manrope(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
            if (order.isPriority) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.red.shade600,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'RUSH',
                  style: GoogleFonts.manrope(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            // Items
            if (order.items.isEmpty)
              Text(
                '${order.itemsCount} item(s) — tap for details',
                style: GoogleFonts.manrope(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textDark,
                ),
              )
            else
              ...order.items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${item.quantity}×  ${item.name}',
                    style: GoogleFonts.manrope(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textDark,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: Color(0xFFE0E0E0)),
            const SizedBox(height: 10),
            // Primary action button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onPrimaryAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: Text(
                  primaryActionLabel,
                  style: GoogleFonts.manrope(
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            if (showRushButton && !order.isPriority) ...[
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onRushFlag,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.red.shade300),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Mark Rush',
                    style: GoogleFonts.manrope(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.red,
                    ),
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
