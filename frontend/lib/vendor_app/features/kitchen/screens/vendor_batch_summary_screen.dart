import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/ops_app_bar.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_model.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/providers/vendor_orders_provider.dart';

class VendorBatchSummaryScreen extends ConsumerStatefulWidget {
  const VendorBatchSummaryScreen({super.key});

  @override
  ConsumerState<VendorBatchSummaryScreen> createState() => _VendorBatchSummaryScreenState();
}

class _VendorBatchSummaryScreenState extends ConsumerState<VendorBatchSummaryScreen> {
  OpsOrderStatus _selectedTargetStatus = OpsOrderStatus.preparing;
  bool _isProcessing = false;
  Map<String, dynamic>? _lastResult;

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(vendorOrdersProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: const OpsAppBar(title: 'Batch Summary'),
      body: stateAsync.when(
        data: (state) {
          final summaryData = _getSummaryData(state.orders);
          
          return Column(
            children: [
              if (_lastResult != null) _buildResultPanel(),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: summaryData.length,
                  itemBuilder: (context, index) {
                    final item = summaryData[index];
                    return _buildItemRow(item);
                  },
                ),
              ),
              _buildBatchActionBar(summaryData),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
      ),
    );
  }

  List<Map<String, dynamic>> _getSummaryData(List<VendorOrderModel> orders) {
    final Map<String, Map<OpsOrderStatus, int>> counts = {};
    
    for (var order in orders) {
      if (order.status == OpsOrderStatus.completed || 
          order.status == OpsOrderStatus.rejected || 
          order.status == OpsOrderStatus.cancelled) continue;

      for (var item in order.items) {
        counts.putIfAbsent(item.name, () => {
          OpsOrderStatus.placed: 0,
          OpsOrderStatus.accepted: 0,
          OpsOrderStatus.preparing: 0,
          OpsOrderStatus.ready: 0,
        });
        counts[item.name]![order.status] = (counts[item.name]![order.status] ?? 0) + item.quantity;
      }
    }

    return counts.entries.map((e) => {
      'name': e.key,
      'counts': e.value,
      'total': e.value.values.reduce((a, b) => a + b),
    }).toList()..sort((a, b) => (b['total'] as int).compareTo(a['total'] as int));
  }

  Widget _buildItemRow(Map<String, dynamic> item) {
    final String name = item['name'];
    final Map<OpsOrderStatus, int> counts = item['counts'];
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => context.push('/vendor/kitchen?filter=$name'),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildCountChip('Pending', counts[OpsOrderStatus.accepted] ?? 0, Colors.indigo),
                  const SizedBox(width: 8),
                  _buildCountChip('Preparing', counts[OpsOrderStatus.preparing] ?? 0, Colors.orange),
                  const SizedBox(width: 8),
                  _buildCountChip('Ready', counts[OpsOrderStatus.ready] ?? 0, Colors.green),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCountChip(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$count',
            style: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color.withOpacity(0.9),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.manrope(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBatchActionBar(List<Map<String, dynamic>> summaryData) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Batch Actions',
              style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<OpsOrderStatus>(
                        value: _selectedTargetStatus,
                        isExpanded: true,
                        items: [
                          OpsOrderStatus.preparing,
                          OpsOrderStatus.ready,
                          OpsOrderStatus.completed,
                        ].map((status) {
                          return DropdownMenuItem(
                            value: status,
                            child: Text(
                              'Set to ${status.name.toUpperCase()}',
                              style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedTargetStatus = val);
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _isProcessing ? null : () => _applyBatchAction(summaryData),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 0,
                  ),
                  child: _isProcessing
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Apply to All', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _applyBatchAction(List<Map<String, dynamic>> summaryData) async {
    setState(() {
      _isProcessing = true;
      _lastResult = null;
    });

    int totalUpdated = 0;
    List<String> allFailedIds = [];

    // Apply to all items in the summary
    for (var item in summaryData) {
      final result = await ref.read(vendorOrdersProvider.notifier).batchUpdateStatusByItem(
        item['name'], 
        _selectedTargetStatus,
      );
      
      if (result['success'] == true) {
        totalUpdated += result['updatedCount'] as int;
        allFailedIds.addAll(result['failedIds'] as List<String>);
      }
    }

    setState(() {
      _isProcessing = false;
      _lastResult = {
        'count': totalUpdated,
        'failedIds': allFailedIds,
        'status': _selectedTargetStatus.name.toUpperCase(),
      };
    });
  }

  Widget _buildResultPanel() {
    final count = _lastResult!['count'];
    final failedIds = _lastResult!['failedIds'] as List<String>;
    final status = _lastResult!['status'];

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: failedIds.isEmpty ? Colors.green.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: failedIds.isEmpty ? Colors.green.shade200 : Colors.orange.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                failedIds.isEmpty ? Icons.check_circle : Icons.warning,
                color: failedIds.isEmpty ? Colors.green.shade700 : Colors.orange.shade700,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Batch Update Complete',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w800,
                    color: failedIds.isEmpty ? Colors.green.shade900 : Colors.orange.shade900,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => setState(() => _lastResult = null),
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$count items updated to $status.',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w600),
          ),
          if (failedIds.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Failed Order IDs: ${failedIds.join(", ")}',
              style: GoogleFonts.manrope(
                fontSize: 12,
                color: Colors.red.shade700,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
