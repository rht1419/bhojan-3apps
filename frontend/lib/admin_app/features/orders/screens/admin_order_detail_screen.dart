import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:bhojan_frontend/features/orders/utils/order_display_utils.dart';
import 'package:bhojan_frontend/features/orders/models/order_tracker_model.dart';
import 'package:bhojan_frontend/admin_app/features/orders/providers/admin_orders_provider.dart';
import 'package:bhojan_frontend/admin_app/features/orders/models/admin_order_model.dart';
import 'package:bhojan_frontend/admin_app/auth/providers/admin_auth_provider.dart';

class AdminOrderDetailScreen extends ConsumerStatefulWidget {
  final String orderId;
  const AdminOrderDetailScreen({super.key, required this.orderId});

  @override
  ConsumerState<AdminOrderDetailScreen> createState() => _AdminOrderDetailScreenState();
}

class _AdminOrderDetailScreenState extends ConsumerState<AdminOrderDetailScreen> {
  @override
  void initState() {
    super.initState();
    // Fetch full detail immediately on load to ensure notes/audit are visible
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(adminOrdersProvider.notifier).refreshOrderDetail(widget.orderId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminOrdersProvider);
    final authState = ref.watch(adminAuthNotifierProvider);
    
    // Find the order in the current state list
    final orderIndex = state.orders.indexWhere((o) => o.orderId == widget.orderId);
    final order = orderIndex != -1 ? state.orders[orderIndex] : null;

    if (state.isLoading && order == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order Detail')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Order not found in cache'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.read(adminOrdersProvider.notifier).refreshOrderDetail(widget.orderId),
                child: const Text('Retry Fetch'),
              ),
            ],
          ),
        ),
      );
    }

    final isSuperAdmin = authState.profile?.role == 'SUPER_ADMIN';

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              shortOrderDisplay(order.orderNumber, orderId: order.orderId),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Text(order.orderType, style: const TextStyle(fontSize: 10, color: Colors.grey)),
            Text(
              order.orderId,
              style: const TextStyle(fontSize: 10, color: Colors.grey, fontFamily: 'monospace'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Refresh Data',
            icon: const Icon(Icons.refresh, color: Colors.blue),
            onPressed: () => ref.read(adminOrdersProvider.notifier).refreshOrderDetail(widget.orderId),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(adminOrdersProvider.notifier).refreshOrderDetail(widget.orderId),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              _buildStatusHeader(order),
              const SizedBox(height: 20),
              _buildPayloadPanels(order),
              const SizedBox(height: 20),
              _buildAdminActions(order, isSuperAdmin),
              const SizedBox(height: 20),
              _buildInternalNotes(order),
              const SizedBox(height: 20),
              _buildAuditTrail(order),
              const SizedBox(height: 40),
            ],
          ),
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
              Text('Current Status: ${order.status.name.toUpperCase()}', 
                style: TextStyle(fontWeight: FontWeight.bold, color: _getStatusColor(order.status))),
              Text('Placed at ${DateFormat('MMM dd, HH:mm').format(order.placedAt)}', 
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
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
              _buildInfoRow('Location', 'Verified Vendor'),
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
              _buildInfoRow('Total Amount', '₹${order.totalAmount.toStringAsFixed(2)}'),
              _buildInfoRow('Payment Method', 'WALLET'),
              _buildInfoRow(
                'Payment Status', 
                order.paymentStatus, 
                color: _getPaymentStatusColor(order.paymentStatus),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAdminActions(AdminOrderModel order, bool isSuperAdmin) {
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
            onTap: () => _showForceStatusDialog(order),
          ),
          const SizedBox(height: 12),
          _buildActionButton(
            label: 'Manual Refund',
            icon: Icons.undo,
            color: Colors.red,
            enabled: isSuperAdmin,
            onTap: () {
              final pStatus = order.paymentStatus.toUpperCase();
              if (pStatus == 'REFUNDED') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Order has already been refunded.'), backgroundColor: Colors.blue),
                );
                return;
              }
              if (pStatus != 'PAID') {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Refund not applicable: Payment is $pStatus (No money was captured)'),
                    backgroundColor: Colors.blueGrey,
                  ),
                );
                return;
              }
              _showRefundDialog(order);
            },
          ),
          const SizedBox(height: 12),
          _buildActionButton(
            label: 'Add Internal Note',
            icon: Icons.note_add_outlined,
            color: Colors.blue,
            onTap: () => _showAddNoteDialog(order),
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
          ? const Center(child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('No internal notes yet', style: TextStyle(color: Colors.grey, fontSize: 12)),
            ))
          : Column(
              children: order.internalNotes.map((note) => Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.03),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: Text(note.note, style: const TextStyle(fontSize: 13))),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                            onPressed: () => _confirmDeleteNote(order.orderId, note.id),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('By ${note.addedBy} • ${DateFormat('MMM dd, HH:mm').format(note.addedAt)}', 
                        style: const TextStyle(fontSize: 10, color: Colors.grey, fontStyle: FontStyle.italic)),
                    ],
                  ),
                ),
              )).toList(),
            ),
    );
  }

  void _confirmDeleteNote(String orderId, String noteId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Note?'),
        content: const Text('This action is permanent and cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              ref.read(adminOrdersProvider.notifier).deleteAdminNote(orderId, noteId);
              Navigator.pop(context);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildAuditTrail(AdminOrderModel order) {
    return _buildDetailCard(
      title: 'System Audit Trail',
      icon: Icons.history,
      child: Column(
        children: order.audit.isEmpty
            ? [const Center(child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('No audit events recorded', style: TextStyle(color: Colors.grey, fontSize: 12)),
              ))]
            : order.audit.map((log) => Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle_outline, size: 14, color: Colors.blue.withOpacity(0.5)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_formatAction(log.action), 
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          Text('By ${log.changedBy} • ${DateFormat('MMM dd, HH:mm').format(log.timestamp)}', 
                            style: const TextStyle(fontSize: 10, color: Colors.grey)),
                          if (log.metadata['reason'] != null && 
                              log.metadata['reason'].toString().isNotEmpty &&
                              log.metadata['reason'].toString() != 'System transition')
                            Container(
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.grey.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text('Reason: ${log.metadata['reason']}', 
                                style: const TextStyle(fontSize: 11, color: Colors.black54)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              )).toList(),
      ),
    );
  }

  void _showForceStatusDialog(AdminOrderModel order) {
    OrderStatus selectedStatus = order.status;
    final reasonController = TextEditingController();
    bool isConfirmed = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Force Status Correction'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('⚠️ Admin overrides bypass database triggers.', 
                style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              DropdownButtonFormField<OrderStatus>(
                value: selectedStatus,
                decoration: const InputDecoration(labelText: 'Target Status', border: OutlineInputBorder()),
                items: OrderStatus.values.map((s) => DropdownMenuItem(value: s, child: Text(s.name.toUpperCase()))).toList(),
                onChanged: (val) => setDialogState(() => selectedStatus = val!),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(labelText: 'Justification / Reason', border: OutlineInputBorder()),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            StatefulBuilder(
              builder: (context, setBtnState) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: isConfirmed,
                    onChanged: (v) => setBtnState(() => isConfirmed = v!),
                  ),
                  const Text('Confirm', style: TextStyle(fontSize: 12)),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: isConfirmed ? () {
                      ref.read(adminOrdersProvider.notifier).forceStatusUpdate(order.orderId, selectedStatus, reasonController.text);
                      Navigator.pop(context);
                    } : null,
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                    child: const Text('Override', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRefundDialog(AdminOrderModel order) {
    final amountController = TextEditingController(text: order.totalAmount.toString());
    final reasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Manual Refund'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              decoration: const InputDecoration(labelText: 'Refund Amount (₹)', prefixText: '₹', border: OutlineInputBorder()),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(labelText: 'Internal Reason', border: OutlineInputBorder()),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final amount = double.tryParse(amountController.text) ?? 0.0;
              ref.read(adminOrdersProvider.notifier).issueRefund(order.orderId, amount, reasonController.text);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Issue Refund', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showAddNoteDialog(AdminOrderModel order) {
    final noteController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Internal Note'),
        content: TextField(
          controller: noteController,
          decoration: const InputDecoration(labelText: 'Note Content', hintText: 'Shared with other admins', border: OutlineInputBorder()),
          maxLines: 4,
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (noteController.text.trim().isNotEmpty) {
                ref.read(adminOrdersProvider.notifier).addAdminNote(order.orderId, noteController.text.trim());
                Navigator.pop(context);
              }
            },
            child: const Text('Add Note'),
          ),
        ],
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
              Text(title.toUpperCase(), 
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.blueGrey, letterSpacing: 1)),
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

  String _formatAction(String action) {
    if (action.startsWith('STATUS_CHANGE_')) {
      final status = action.replaceFirst('STATUS_CHANGE_', '');
      return 'Status Change: ${status[0] + status.substring(1).toLowerCase()}';
    }
    return action.split('_').map((word) => word[0] + word.substring(1).toLowerCase()).join(' ');
  }

  Color _getPaymentStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'PAID': return Colors.green;
      case 'PENDING': return Colors.orange;
      case 'REFUNDED': return Colors.blue;
      case 'FAILED': return Colors.red;
      default: return Colors.grey;
    }
  }
}
