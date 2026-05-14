import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:vendor_app/features/vendor_core/widgets/ops_app_bar.dart';
import 'package:vendor_app/features/vendor_core/widgets/order_card_compact.dart';
import 'package:vendor_app/features/vendor_core/widgets/status_chip.dart';
import '../models/vendor_order_model.dart';
import '../providers/vendor_orders_provider.dart';

class VendorBulkOrdersScreen extends ConsumerStatefulWidget {
  const VendorBulkOrdersScreen({super.key});

  @override
  ConsumerState<VendorBulkOrdersScreen> createState() => _VendorBulkOrdersScreenState();
}

class _VendorBulkOrdersScreenState extends ConsumerState<VendorBulkOrdersScreen> {
  final Set<String> _selectedIds = {};
  final TextEditingController _etaController = TextEditingController(text: '45m');

  @override
  void dispose() {
    _etaController.dispose();
    super.dispose();
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleAll(List<VendorOrderModel> availableOrders) {
    setState(() {
      if (_selectedIds.length == availableOrders.length) {
        _selectedIds.clear();
      } else {
        _selectedIds.addAll(availableOrders.map((e) => e.id));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(vendorOrdersProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: const OpsAppBar(title: 'Bulk Orders'),
      body: stateAsync.when(
        data: (state) {
          final bulkPlacedOrders = state.orders
              .where((o) => o.orderType.toLowerCase() == 'bulk' && o.status == OpsOrderStatus.placed)
              .toList();

          double totalSelectedValue = bulkPlacedOrders
              .where((o) => _selectedIds.contains(o.id))
              .fold(0, (sum, o) => sum + o.amount);

          return Column(
            children: [
              // Group Summary Header
              _buildSummaryHeader(bulkPlacedOrders.length, totalSelectedValue, bulkPlacedOrders),
              
              // Order List
              Expanded(
                child: bulkPlacedOrders.isEmpty
                    ? Center(
                        child: Text(
                          'No pending bulk orders',
                          style: GoogleFonts.manrope(color: Colors.grey.shade500, fontSize: 16),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(top: 8, bottom: 8),
                        itemCount: bulkPlacedOrders.length,
                        itemBuilder: (context, index) {
                          final order = bulkPlacedOrders[index];
                          return OrderCardCompact(
                            key: ValueKey(order.id),
                            orderId: order.id,
                            timeElapsed: order.timeElapsed,
                            itemsCount: order.itemsCount,
                            amount: order.amount,
                            status: order.status,
                            orderType: order.orderType,
                            isSelected: _selectedIds.contains(order.id),
                            onSelected: (val) => _toggleSelection(order.id),
                            errorMessage: order.bulkErrorMessage,
                          );
                        },
                      ),
              ),

              // Sticky Bulk Action Bar
              if (bulkPlacedOrders.isNotEmpty)
                _buildStickyActionBar(),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  Widget _buildSummaryHeader(int totalOrders, double selectedValue, List<VendorOrderModel> availableOrders) {
    bool allSelected = availableOrders.isNotEmpty && _selectedIds.length == availableOrders.length;
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              SizedBox(
                height: 24,
                width: 24,
                child: Checkbox(
                  value: availableOrders.isEmpty ? false : allSelected,
                  onChanged: availableOrders.isEmpty ? null : (val) => _toggleAll(availableOrders),
                  activeColor: Colors.blue.shade600,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_selectedIds.length} Selected',
                    style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '₹${selectedValue.toStringAsFixed(0)} Total Value',
                    style: GoogleFonts.manrope(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStickyActionBar() {
    bool hasSelection = _selectedIds.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              flex: 1,
              child: TextField(
                controller: _etaController,
                decoration: InputDecoration(
                  labelText: 'ETA',
                  hintText: 'e.g. 45m',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: hasSelection
                    ? () {
                        final provider = ref.read(vendorOrdersProvider.notifier);
                        provider.bulkAcceptOrders(_selectedIds.toList(), _etaController.text);
                        // Optional: Clear selection after dispatch, but keeping it shows error states better
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF004D2C),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  disabledForegroundColor: Colors.grey.shade500,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(
                  'Accept Selected',
                  style: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

