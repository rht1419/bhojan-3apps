import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/features/orders/models/order_tracker_model.dart';
import 'package:bhojan_frontend/admin_app/features/orders/providers/admin_orders_provider.dart';
import 'package:bhojan_frontend/admin_app/features/orders/models/admin_order_model.dart';
import 'package:bhojan_frontend/admin_app/auth/providers/admin_auth_provider.dart';

class AdminOrderDetailScreen extends ConsumerWidget {
  final String orderId;
  const AdminOrderDetailScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(adminOrdersProvider);
    final authState = ref.watch(adminAuthNotifierProvider);
    
    if (state.isLoading && state.orders.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (state.orders.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order Detail')),
        body: const Center(child: Text('No orders found')),
      );
    }

    final order = state.orders.firstWhere(
      (o) => o.orderId == orderId, 
      orElse: () => state.orders.first
    );
    final isSuperAdmin = authState.profile?.role == 'SUPER_ADMIN';

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(order.orderNumber, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text(order.orderType, style: const TextStyle(fontSize: 10, color: Colors.grey)),
          ],
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _buildStatusHeader(order),
            const SizedBox(height: 20),
            _buildPayloadPanels(order),
            const SizedBox(height: 20),
            _buildAdminActions(context, ref, order, isSuperAdmin),
            const SizedBox(height: 20),
            _buildInternalNotes(order),
            const SizedBox(height: 20),
            _buildAuditTrail(order),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusHeader(AdminOrderModel order) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _getStatusColor(order.status).withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _getStatusColor(order.status).withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: _getStatusColor(order.status)),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Current Status: ${order.status.name.toUpperCase()}', style: TextStyle(fontWeight: FontWeight.bold, color: _getStatusColor(order.status))),
              Text('Placed at ${DateFormat('MMM dd, HH:mm').format(order.placedAt)}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPayloadPanels(AdminOrderModel order) {
    return Column(
      children: [
        _buildDetailCard(
          title: 'Customer Context',
          icon: Icons.person_outline,
          child: Column(
            children: [
              _buildInfoRow('Name', order.userName),
              _buildInfoRow('Tenant', order.tenantName),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildDetailCard(
          title: 'Vendor Context',
          icon: Icons.storefront_outlined,
          child: Column(
            children: [
              _buildInfoRow('Business Name', order.vendorName),
              _buildInfoRow('Location', 'Floor 3, Zone B'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildDetailCard(
          title: 'Items & Charges',
          icon: Icons.receipt_long_outlined,
          child: Column(
            children: [
              ...order.items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${item.quantity}x ${item.name}', style: const TextStyle(fontSize: 13)),
                    Text('₹${(item.price * item.quantity).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              )),
              const Divider(),
              _buildInfoRow('Subtotal', '₹${order.totalAmount.toStringAsFixed(2)}'),
              _buildInfoRow('Payment Method', 'WALLET'),
              _buildInfoRow('Payment Status', order.paymentStatus, color: Colors.green),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdminActions(BuildContext context, WidgetRef ref, AdminOrderModel order, bool isSuperAdmin) {
    return _buildDetailCard(
      title: 'Admin Operations',
      icon: Icons.settings_applications_outlined,
      child: Column(
        children: [
          _buildActionButton(
            label: 'Force Status Update',
            icon: Icons.bolt,
            color: Colors.orange,
            enabled: isSuperAdmin,
            onTap: () => _showForceStatusDialog(context, ref, order),
          ),
          const SizedBox(height: 12),
          _buildActionButton(
            label: 'Manual Refund',
            icon: Icons.undo,
            color: Colors.red,
            onTap: () {},
          ),
          const SizedBox(height: 12),
          _buildActionButton(
            label: 'Add Internal Note',
            icon: Icons.note_add_outlined,
            color: Colors.blue,
            onTap: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildInternalNotes(AdminOrderModel order) {
    return _buildDetailCard(
      title: 'Internal Notes',
      icon: Icons.notes,
      child: order.internalNotes.isEmpty
          ? const Center(child: Text('No internal notes', style: TextStyle(color: Colors.grey, fontSize: 12)))
          : Column(
              children: order.internalNotes.map((note) => Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(note.note, style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('By ${note.addedBy} • ${DateFormat('MMM dd, HH:mm').format(note.addedAt)}', 
                      style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  ],
                ),
              )).toList(),
            ),
    );
  }

  Widget _buildAuditTrail(AdminOrderModel order) {
    return _buildDetailCard(
      title: 'System Audit Trail',
      icon: Icons.history,
      child: Column(
        children: order.audit.isEmpty
            ? [const Center(child: Text('No audit events recorded', style: TextStyle(color: Colors.grey, fontSize: 12)))]
            : order.audit.map((log) => Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.circle, size: 8, color: Colors.blueGrey),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(log.action, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          Text('By ${log.changedBy} • ${DateFormat('HH:mm').format(log.timestamp)}', 
                            style: const TextStyle(fontSize: 10, color: Colors.grey)),
                          if (log.metadata['reason'] != null)
                            Text('Reason: ${log.metadata['reason']}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                        ],
                      ),
                    ),
                  ],
                ),
              )).toList(),
      ),
    );
  }

  void _showForceStatusDialog(BuildContext context, WidgetRef ref, AdminOrderModel order) {
    OrderStatus selectedStatus = order.status;
    final reasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Force Status Correction'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('⚠️ This action overrides standard workflow rules.', 
                style: TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              DropdownButtonFormField<OrderStatus>(
                value: selectedStatus,
                decoration: const InputDecoration(labelText: 'New Status'),
                items: OrderStatus.values.map((s) => DropdownMenuItem(value: s, child: Text(s.name.toUpperCase()))).toList(),
                onChanged: (val) => setState(() => selectedStatus = val!),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(labelText: 'Justification'),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                ref.read(adminOrdersProvider.notifier).forceStatusUpdate(order.orderId, selectedStatus, reasonController.text);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Force Update', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailCard({required String title, required IconData icon, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: Colors.blueGrey),
              const SizedBox(width: 8),
              Text(title.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.blueGrey, letterSpacing: 1)),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildActionButton({required String label, required IconData icon, required Color color, bool enabled = true, required VoidCallback onTap}) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.5,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withOpacity(0.1)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 12),
              Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
              const Spacer(),
              const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.completed: return Colors.green;
      case OrderStatus.cancelled: return Colors.red;
      case OrderStatus.preparing: return Colors.orange;
      case OrderStatus.ready: return Colors.blue;
      default: return Colors.grey;
    }
  }
}
