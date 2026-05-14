import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/vendor_order_item.dart';
import '../providers/vendor_orders_provider.dart';

class VendorEditOrderSheet extends ConsumerStatefulWidget {
  final String orderId;
  final List<VendorOrderItem> items;

  const VendorEditOrderSheet({
    super.key,
    required this.orderId,
    required this.items,
  });

  @override
  ConsumerState<VendorEditOrderSheet> createState() => _VendorEditOrderSheetState();
}

class _VendorEditOrderSheetState extends ConsumerState<VendorEditOrderSheet> {
  late List<_EditableItem> _editableItems;
  final _reasonController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _editableItems = widget.items
        .map((i) => _EditableItem(item: i, quantity: i.quantity, removed: false))
        .toList();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  double get _newTotal => _editableItems
      .where((e) => !e.removed)
      .fold(0, (sum, e) => sum + (e.item.price * e.quantity));

  bool get _hasChanges {
    for (final e in _editableItems) {
      if (e.removed) return true;
      if (e.quantity != e.item.quantity) return true;
    }
    return false;
  }

  bool get _canSubmit =>
      _hasChanges && _reasonController.text.trim().isNotEmpty && !_isSubmitting;

  Future<void> _submit() async {
    final reason = _reasonController.text.trim();
    if (!_canSubmit) return;

    setState(() => _isSubmitting = true);

    final updateItems = _editableItems
        .where((e) => !e.removed && e.quantity != e.item.quantity)
        .map((e) => {'order_item_id': e.item.id, 'quantity': e.quantity})
        .toList();

    final removeItemIds = _editableItems
        .where((e) => e.removed)
        .map((e) => e.item.id)
        .toList();

    final ok = await ref.read(vendorOrdersProvider.notifier).editOrderById(
          widget.orderId,
          updateItems: updateItems.isEmpty ? null : updateItems,
          removeItemIds: removeItemIds.isEmpty ? null : removeItemIds,
          reason: reason,
        );

    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Order updated. Customer notified.' : 'Failed to update order.'),
        backgroundColor: ok ? Colors.green.shade700 : Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 20),
            Text('Edit Order', style: GoogleFonts.plusJakartaSans(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Remove or adjust items. Customer will be notified.',
                style: GoogleFonts.manrope(fontSize: 13, color: Colors.grey.shade600)),
            const SizedBox(height: 20),

            // Item list
            ..._editableItems.map((e) => _buildItemRow(e)),

            const SizedBox(height: 16),

            // New total
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('New Total', style: GoogleFonts.manrope(fontWeight: FontWeight.w700, color: Colors.grey.shade700)),
                  Text('₹${_newTotal.toStringAsFixed(2)}',
                      style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF004D2C))),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Reason field
            TextField(
              controller: _reasonController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Reason for edit *',
                hintText: 'e.g. Item out of stock',
                hintStyle: GoogleFonts.manrope(color: Colors.grey.shade400),
                filled: true,
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF004D2C))),
                contentPadding: const EdgeInsets.all(14),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            // Submit
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _canSubmit ? _submit : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF004D2C),
                  disabledBackgroundColor: Colors.grey.shade200,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text('Confirm Changes', style: GoogleFonts.manrope(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemRow(_EditableItem e) {
    return Opacity(
      opacity: e.removed ? 0.4 : 1.0,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: e.removed ? Colors.red.shade50 : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: e.removed ? Colors.red.shade200 : Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.item.name, style: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 14,
                      decoration: e.removed ? TextDecoration.lineThrough : null)),
                  if (e.item.variant != null)
                    Text(e.item.variant!, style: GoogleFonts.manrope(fontSize: 12, color: Colors.grey.shade600)),
                ],
              ),
            ),
            if (!e.removed) ...[
              _QtyButton(
                icon: Icons.remove,
                onTap: e.quantity > 1 ? () => setState(() => e.quantity--) : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('${e.quantity}', style: GoogleFonts.manrope(fontWeight: FontWeight.w800, fontSize: 16)),
              ),
              _QtyButton(
                icon: Icons.add,
                onTap: () => setState(() => e.quantity++),
              ),
              const SizedBox(width: 8),
            ],
            IconButton(
              icon: Icon(e.removed ? Icons.undo : Icons.delete_outline,
                  color: e.removed ? Colors.green.shade700 : Colors.red.shade400, size: 20),
              onPressed: () => setState(() => e.removed = !e.removed),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditableItem {
  final VendorOrderItem item;
  int quantity;
  bool removed;
  _EditableItem({required this.item, required this.quantity, required this.removed});
}

class _QtyButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _QtyButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28, height: 28,
        decoration: BoxDecoration(
          color: onTap != null ? Colors.white : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Icon(icon, size: 16, color: onTap != null ? Colors.grey.shade800 : Colors.grey.shade300),
      ),
    );
  }
}

