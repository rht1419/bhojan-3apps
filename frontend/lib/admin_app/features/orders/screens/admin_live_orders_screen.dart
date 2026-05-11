import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/features/orders/models/order_tracker_model.dart';
import 'package:bhojan_frontend/admin_app/features/orders/providers/admin_orders_provider.dart';
import 'package:bhojan_frontend/admin_app/features/orders/services/admin_orders_service.dart';
import 'package:bhojan_frontend/admin_app/features/orders/models/admin_order_model.dart';
import 'package:bhojan_frontend/features/orders/utils/order_display_utils.dart';

class AdminLiveOrdersScreen extends ConsumerStatefulWidget {
  const AdminLiveOrdersScreen({super.key});

  @override
  ConsumerState<AdminLiveOrdersScreen> createState() => _AdminLiveOrdersScreenState();
}

class _AdminLiveOrdersScreenState extends ConsumerState<AdminLiveOrdersScreen> {
  String _statusFilter = 'ALL';
  String _tenantFilter = 'ALL';
  String _vendorFilter = 'ALL';
  DateTimeRange? _dateRange;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminOrdersProvider);
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 900;

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text('Live Orders', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () => ref.read(adminOrdersProvider.notifier).loadOrders(
                  tenantId: _tenantFilter,
                  vendorId: _vendorFilter,
                  status: _statusFilter,
                  dateRange: _dateRange,
                ),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: () async {
              try {
                final result = await ref.read(adminOrdersServiceProvider).exportOrders(
                      tenantId: _tenantFilter,
                      vendorId: _vendorFilter,
                      status: _statusFilter,
                      dateRange: _dateRange,
                    );
                final csv = result['csv'] as String;
                final filename = result['filename'] as String;

                // For web, use data URI or blob
                final encodedCsv = Uri.encodeComponent(csv);
                final url = 'data:text/csv;charset=utf-8,$encodedCsv';
                await launchUrl(Uri.parse(url));

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Exported $filename')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Export failed: $e')),
                  );
                }
              }
            },
            tooltip: 'Export CSV',
            icon: const Icon(Icons.file_download_outlined, color: Colors.blue),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildFilterBar(state),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.read(adminOrdersProvider.notifier).loadOrders(),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _buildKPISection(state.kpis, isMobile),
                  const SizedBox(height: 24),
                  _buildOrdersTable(state.orders, state.isLoading),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onFilterChanged() {
    ref.read(adminOrdersProvider.notifier).loadOrders(
      tenantId: _tenantFilter,
      vendorId: _vendorFilter,
      status: _statusFilter,
      dateRange: _dateRange,
    );
  }

  Widget _buildFilterBar(AdminOrdersState state) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildFilterDropdown('Tenant', _tenantFilter, state.availableTenants, (val) {
                if (val != null) {
                  setState(() => _tenantFilter = val);
                  _onFilterChanged();
                }
              })),
              const SizedBox(width: 12),
              Expanded(child: _buildFilterDropdown('Vendor', _vendorFilter, state.availableVendors, (val) {
                if (val != null) {
                  setState(() => _vendorFilter = val);
                  _onFilterChanged();
                }
              })),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildStatusDropdown('Status', _statusFilter, ['ALL', 'ACTIVE', 'COMPLETED', 'CANCELLED'], (val) {
                if (val != null) {
                  setState(() => _statusFilter = val);
                  _onFilterChanged();
                }
              })),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2023),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                    );
                    if (picked != null) {
                      setState(() => _dateRange = picked);
                      _onFilterChanged();
                    }
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Date Range', style: TextStyle(fontSize: 10, color: Colors.grey)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.calendar_today, size: 14, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Text(
                            _dateRange == null ? 'Select Dates' : '${DateFormat('MM/dd').format(_dateRange!.start)} - ${DateFormat('MM/dd').format(_dateRange!.end)}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterDropdown(String label, String value, List<FilterOption> items, ValueChanged<String?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
        DropdownButton<String>(
          value: items.any((e) => e.id == value) ? value : items.first.id,
          isExpanded: true,
          underline: const SizedBox(),
          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.bold, fontSize: 13),
          items: items
              .map((f) => DropdownMenuItem(value: f.id, child: Text(f.name)))
              .toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildStatusDropdown(String label, String value, List<String> items, ValueChanged<String?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
        DropdownButton<String>(
          value: items.contains(value) ? value : items.first,
          isExpanded: true,
          underline: const SizedBox(),
          style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.bold, fontSize: 13),
          items: items
              .map((s) => DropdownMenuItem(value: s, child: Text(s)))
              .toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildKPISection(AdminOrderKPIs kpis, bool isMobile) {
    if (isMobile) {
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.4,
        children: [
          _buildKPICard('Total Orders', kpis.totalOrders.toString(), Icons.shopping_bag_outlined, Colors.blue),
          _buildKPICard('Revenue', '₹${kpis.totalRevenue.toInt()}', Icons.payments_outlined, Colors.green),
          _buildKPICard('Refunds', kpis.pendingRefunds.toString(), Icons.undo_outlined, Colors.red),
          _buildKPICard('Completion', '${kpis.completionRate}%', Icons.check_circle_outline, Colors.orange),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: _buildKPICard('Total Orders', kpis.totalOrders.toString(), Icons.shopping_bag_outlined, Colors.blue)),
        const SizedBox(width: 8),
        Expanded(child: _buildKPICard('Revenue', '₹${kpis.totalRevenue.toInt()}', Icons.payments_outlined, Colors.green)),
        const SizedBox(width: 8),
        Expanded(child: _buildKPICard('Refunds', kpis.pendingRefunds.toString(), Icons.undo_outlined, Colors.red)),
        const SizedBox(width: 8),
        Expanded(child: _buildKPICard('Completion', '${kpis.completionRate}%', Icons.check_circle_outline, Colors.orange)),
      ],
    );
  }

  Widget _buildKPICard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 8)],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildOrdersTable(List<AdminOrderModel> orders, bool isLoading) {
    if (isLoading && orders.isEmpty) {
      return const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('ALL ORDERS', style: AppTextStyles.labelLarge.copyWith(letterSpacing: 1.2, color: Colors.grey.shade600)),
            Text('${orders.length} orders found', style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
          ),
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: orders.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final order = orders[index];
              return ListTile(
                onTap: () => context.push('/admin/orders/${order.orderId}'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                title: Row(
                  children: [
                    Text(
                      shortOrderDisplay(order.orderNumber, orderId: order.orderId),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(width: 8),
                    _buildStatusChip(order.status),
                    const Spacer(),
                    Text('₹${order.totalAmount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.business, size: 12, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(order.tenantName, style: const TextStyle(fontSize: 12, color: Colors.black87)),
                        const SizedBox(width: 12),
                        const Icon(Icons.storefront, size: 12, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(order.vendorName, style: const TextStyle(fontSize: 12, color: Colors.black87)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(4)),
                          child: Text(order.orderType, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.blueGrey)),
                        ),
                        const SizedBox(width: 8),
                        Text(DateFormat('MMM dd, HH:mm').format(order.placedAt), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      ],
                    ),
                  ],
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStatusChip(OrderStatus status) {
    Color color;
    switch (status) {
      case OrderStatus.completed: color = Colors.green; break;
      case OrderStatus.cancelled: color = Colors.red; break;
      case OrderStatus.preparing: color = Colors.orange; break;
      case OrderStatus.ready: color = Colors.blue; break;
      default: color = Colors.grey;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(status.name.toUpperCase(), style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
    );
  }
}
