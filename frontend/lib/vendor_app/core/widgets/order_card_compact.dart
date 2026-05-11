import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:bhojan_frontend/features/orders/utils/order_display_utils.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';

class OrderCardCompact extends StatelessWidget {
  final String orderId;
  /// Human-readable order number from API (same as customer app).
  final String? orderNumber;
  final String timeElapsed;
  final int itemsCount;
  final double amount;
  final OpsOrderStatus status;
  final String orderType;
  final VoidCallback? onOpen;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;
  final bool? isSelected;
  final ValueChanged<bool?>? onSelected;
  final String? errorMessage;
  final String? customerName;
  final List<String>? itemSummary;
  final String? specialNotes;

  const OrderCardCompact({
    super.key,
    required this.orderId,
    this.orderNumber,
    required this.timeElapsed,
    required this.itemsCount,
    required this.amount,
    required this.status,
    required this.orderType,
    this.onOpen,
    this.onAccept,
    this.onReject,
    this.isSelected,
    this.onSelected,
    this.errorMessage,
    this.customerName,
    this.itemSummary,
    this.specialNotes,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: isSelected == true ? Colors.blue.shade50 : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: errorMessage != null 
              ? Colors.red.shade300 
              : (isSelected == true ? Colors.blue.shade300 : Colors.grey.shade200),
          width: isSelected == true || errorMessage != null ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onSelected != null ? () => onSelected!(!(isSelected ?? false)) : onOpen,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (errorMessage != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade100),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, size: 16, color: Colors.red.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            errorMessage!,
                            style: GoogleFonts.manrope(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.red.shade700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (onSelected != null) ...[
                      SizedBox(
                        height: 24,
                        width: 24,
                        child: Checkbox(
                          value: isSelected ?? false,
                          onChanged: onSelected,
                          activeColor: Colors.blue.shade600,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text(
                                shortOrderDisplay(orderNumber, orderId: orderId),
                                style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(4)),
                                child: Text(
                                  orderType,
                                  style: GoogleFonts.manrope(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.grey.shade600),
                                ),
                              ),
                            ],
                          ),
                          StatusChip(status: status),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildInfoCol(Icons.timer_outlined, timeElapsed, 'Elapsed'),
                    _buildInfoCol(Icons.shopping_bag_outlined, '$itemsCount Items', 'Contents'),
                    _buildInfoCol(Icons.payments_outlined, '₹${amount.toStringAsFixed(2)}', 'Total'),
                  ],
                ),
                if (customerName != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.person_outline, size: 16, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text(customerName!, style: GoogleFonts.manrope(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade800)),
                    ],
                  ),
                ],
                if (itemSummary != null && itemSummary!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    itemSummary!.join(', '),
                    style: GoogleFonts.manrope(fontSize: 12, color: Colors.grey.shade600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (specialNotes != null && specialNotes!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.note_alt_outlined, size: 14, color: Colors.orange.shade700),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          specialNotes!,
                          style: GoogleFonts.manrope(
                            fontSize: 12,
                            color: Colors.orange.shade800,
                            fontStyle: FontStyle.italic,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                if (onAccept != null || onReject != null) ...[
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (onReject != null)
                        TextButton(
                          onPressed: onReject,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text('Reject', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
                        ),
                      if (onAccept != null) ...[
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: onAccept,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF004D2C),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          child: Text('Accept Order', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
                        ),
                      ]
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCol(IconData icon, String value, String label) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade500),
        const SizedBox(width: 4),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: GoogleFonts.manrope(fontSize: 13, fontWeight: FontWeight.w700)),
            Text(label, style: GoogleFonts.manrope(fontSize: 10, color: Colors.grey.shade500)),
          ],
        ),
      ],
    );
  }
}
