import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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

  Color _statusAccentColor(OpsOrderStatus status) {
    switch (status) {
      case OpsOrderStatus.accepted: return Colors.indigo.shade400;
      case OpsOrderStatus.preparing: return Colors.orange.shade600;
      case OpsOrderStatus.ready: return Colors.green.shade600;
      default: return Colors.grey.shade400;
    }
  }

  Color _statusBgColor(OpsOrderStatus status) {
    switch (status) {
      case OpsOrderStatus.accepted: return Colors.indigo.shade50;
      case OpsOrderStatus.preparing: return Colors.orange.shade50;
      case OpsOrderStatus.ready: return Colors.green.shade50;
      default: return Colors.white;
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isUrgent = order.eta.endsWith('m') && int.tryParse(order.eta.replaceAll('m', '')) != null && int.parse(order.eta.replaceAll('m', '')) < 5;

    return GestureDetector(
      onTap: onTap,
      child: Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _statusBgColor(order.status),
        borderRadius: BorderRadius.circular(12),
        border: Border(
          left: BorderSide(
            color: order.isPriority ? Colors.red.shade600 : _statusAccentColor(order.status),
            width: 4,
          ),
          top: BorderSide(color: _statusAccentColor(order.status).withValues(alpha: 0.3)),
          right: BorderSide(color: _statusAccentColor(order.status).withValues(alpha: 0.3)),
          bottom: BorderSide(color: _statusAccentColor(order.status).withValues(alpha: 0.3)),
        ),
        boxShadow: [
          BoxShadow(color: _statusAccentColor(order.status).withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        '#${order.orderNumber.isNotEmpty ? order.orderNumber : order.id}',
                        style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                    if (order.isPriority) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.red.shade600,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bolt, color: Colors.white, size: 11),
                          const SizedBox(width: 2),
                          Text(
                            'RUSH',
                            style: GoogleFonts.manrope(
                              fontSize: 10,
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
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isUrgent ? Colors.red.shade50 : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: isUrgent ? Colors.red.shade200 : Colors.transparent),
                ),
                child: Text(
                  'ETA: ${order.eta}',
                  style: GoogleFonts.manrope(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isUrgent ? Colors.red.shade700 : Colors.grey.shade700,
                  ),
                ),
              ),
            ],
          ),
          if (order.status == OpsOrderStatus.placed && order.isApproachingTimeout) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.timer_outlined, size: 14, color: Colors.red.shade700),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Auto-cancels in ${order.autoRejectMinsRemaining} min — accept now',
                      style: GoogleFonts.manrope(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.red.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),

          // Items (Mocked detailed items since model only has itemsCount)
          Text(
            '${order.itemsCount}x Standard Items',
            style: GoogleFonts.manrope(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.grey.shade800),
          ),
          const SizedBox(height: 10),

          // Stage indicator
          Builder(builder: (context) {
            final accent = _statusAccentColor(order.status);
            return Row(
              children: [
                _stageDot('ACC', order.status.index >= 1, order.status.index == 1, accent),
                _stageConnector(order.status.index >= 2, accent),
                _stageDot('PREP', order.status.index >= 2, order.status.index == 2, accent),
                _stageConnector(order.status.index >= 3, accent),
                _stageDot('RDY', order.status.index >= 3, order.status.index == 3, accent),
              ],
            );
          }),
          const SizedBox(height: 12),

          // Dietary tags
          if (order.dietaryTags.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              children: order.dietaryTags.map((tag) {
                bool isVeg = tag.toLowerCase() == 'veg';
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isVeg ? Colors.green.shade50 : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: isVeg ? Colors.green.shade200 : Colors.orange.shade200),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 8, color: isVeg ? Colors.green.shade700 : Colors.orange.shade700),
                      const SizedBox(width: 4),
                      Text(tag, style: GoogleFonts.manrope(fontSize: 10, fontWeight: FontWeight.w700, color: isVeg ? Colors.green.shade700 : Colors.orange.shade700)),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
          
          const Divider(height: 1),
          const SizedBox(height: 8),

          // Actions
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onPrimaryAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: _statusAccentColor(order.status),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(primaryActionLabel, style: GoogleFonts.manrope(fontWeight: FontWeight.w700, color: Colors.white)),
                ],
              ),
            ),
          ),
          if (showRushButton && !order.isPriority) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onRushFlag,
                icon: const Icon(Icons.bolt, size: 14, color: Colors.red),
                label: Text(
                  'Mark Rush',
                  style: GoogleFonts.manrope(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.red,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.red.shade300),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
    );
  }

  Widget _stageDot(String label, bool isCompleted, bool isActive, Color accentColor) {
    return Column(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: isCompleted ? accentColor : Colors.grey.shade300,
            shape: BoxShape.circle,
            border: isActive ? Border.all(color: accentColor.withValues(alpha: 0.4), width: 3) : null,
          ),
          child: isCompleted ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
        ),
        const SizedBox(height: 2),
        Text(label, style: GoogleFonts.manrope(fontSize: 8, fontWeight: FontWeight.w700, color: isActive ? accentColor : Colors.grey.shade500)),
      ],
    );
  }

  Widget _stageConnector(bool isActive, Color accentColor) {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(bottom: 14),
        color: isActive ? accentColor : Colors.grey.shade300,
      ),
    );
  }
}
