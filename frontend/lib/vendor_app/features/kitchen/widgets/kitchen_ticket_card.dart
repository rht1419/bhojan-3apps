import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_model.dart';

class KitchenTicketCard extends StatelessWidget {
  final VendorOrderModel order;
  final VoidCallback? onPrimaryAction;
  final VoidCallback? onTap;
  final String primaryActionLabel;
  final Color primaryActionColor;

  const KitchenTicketCard({
    super.key,
    required this.order,
    this.onPrimaryAction,
    this.onTap,
    required this.primaryActionLabel,
    required this.primaryActionColor,
  });

  @override
  Widget build(BuildContext context) {
    bool isUrgent = order.eta.endsWith('m') && int.tryParse(order.eta.replaceAll('m', '')) != null && int.parse(order.eta.replaceAll('m', '')) < 5;

    return GestureDetector(
      onTap: onTap,
      child: Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '#${order.id}',
                style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800),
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
          const SizedBox(height: 8),

          // Items (Mocked detailed items since model only has itemsCount)
          Text(
            '${order.itemsCount}x Standard Items',
            style: GoogleFonts.manrope(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.grey.shade800),
          ),
          const SizedBox(height: 10),

          // Stage indicator
          Row(
            children: [
              _stageDot('ACC', order.status.index >= 1, order.status.index == 1),
              _stageConnector(order.status.index >= 2),
              _stageDot('PREP', order.status.index >= 2, order.status.index == 2),
              _stageConnector(order.status.index >= 3),
              _stageDot('RDY', order.status.index >= 3, order.status.index == 3),
            ],
          ),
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
                backgroundColor: primaryActionColor,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Text(primaryActionLabel, style: GoogleFonts.manrope(fontWeight: FontWeight.w700, color: Colors.white)),
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _stageDot(String label, bool isCompleted, bool isActive) {
    return Column(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: isCompleted ? Colors.blue.shade600 : Colors.grey.shade300,
            shape: BoxShape.circle,
            border: isActive ? Border.all(color: Colors.blue.shade200, width: 3) : null,
          ),
          child: isCompleted ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
        ),
        const SizedBox(height: 2),
        Text(label, style: GoogleFonts.manrope(fontSize: 8, fontWeight: FontWeight.w700, color: isActive ? Colors.blue.shade700 : Colors.grey.shade500)),
      ],
    );
  }

  Widget _stageConnector(bool isActive) {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(bottom: 14),
        color: isActive ? Colors.blue.shade600 : Colors.grey.shade300,
      ),
    );
  }
}
