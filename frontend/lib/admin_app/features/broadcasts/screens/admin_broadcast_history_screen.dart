import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/admin_app/features/broadcasts/models/admin_broadcast_model.dart';
import 'package:bhojan_frontend/admin_app/features/broadcasts/providers/admin_broadcast_provider.dart';

class AdminBroadcastHistoryScreen extends ConsumerWidget {
  const AdminBroadcastHistoryScreen({super.key});

  void _showReportModal(BuildContext context, AdminBroadcastModel broadcast) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => _BroadcastReportPanel(broadcast: broadcast),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(adminBroadcastProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text('Broadcast History', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: () => ref.read(adminBroadcastProvider.notifier).loadBroadcasts(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: state.isLoading && state.broadcasts.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: state.broadcasts.length,
              itemBuilder: (context, index) {
                final broadcast = state.broadcasts[index];
                return _BroadcastCard(
                  broadcast: broadcast,
                  onViewReport: () => _showReportModal(context, broadcast),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/admin/broadcasts/new'),
        backgroundColor: AppColors.primary,
        label: const Text('New Broadcast', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        icon: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}

class _BroadcastCard extends ConsumerWidget {
  final AdminBroadcastModel broadcast;
  final VoidCallback onViewReport;
  const _BroadcastCard({required this.broadcast, required this.onViewReport});

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Broadcast?'),
        content: const Text('This will permanently delete this broadcast and all its delivery analytics. This action cannot be undone and will free up database storage.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              ref.read(adminBroadcastProvider.notifier).deleteBroadcast(broadcast.id);
              Navigator.pop(context);
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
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
              _buildStatusChip(broadcast.status),
              const Spacer(),
              Text(DateFormat('MMM dd, HH:mm').format(broadcast.sentAt), 
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
              const SizedBox(width: 8),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => _confirmDelete(context, ref),
                icon: const Icon(Icons.delete_outline, color: Colors.grey, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(broadcast.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(broadcast.segmentType.replaceAll('_', ' '), style: TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSimpleStat('Reach', broadcast.totalSent.toString()),
              _buildSimpleStat('Opened', broadcast.openedCount.toString()),
              _buildSimpleStat('CTR', '${broadcast.ctrPct}%'),
              OutlinedButton(
                onPressed: onViewReport,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('View Report', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildStatusChip(BroadcastStatus status) {
    Color color;
    switch (status) {
      case BroadcastStatus.sent: color = Colors.green; break;
      case BroadcastStatus.queued: color = Colors.blue; break;
      case BroadcastStatus.scheduled: color = Colors.orange; break;
      case BroadcastStatus.failed: color = Colors.red; break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(status.name.toUpperCase(), style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
    );
  }
}

class _BroadcastReportPanel extends StatelessWidget {
  final AdminBroadcastModel broadcast;
  const _BroadcastReportPanel({required this.broadcast});

  @override
  Widget build(BuildContext context) {
    final double deliveryRate = broadcast.totalSent > 0 ? broadcast.deliveredCount / broadcast.totalSent : 0.0;

    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Broadcast Report', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const Spacer(),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ],
          ),
          const SizedBox(height: 8),
          Text(broadcast.title, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 32),
          
          GridView.count(
            shrinkWrap: true,
            crossAxisCount: 3,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            childAspectRatio: 1.5,
            children: [
              _buildBigStat('Sent', broadcast.totalSent.toString(), Colors.blue),
              _buildBigStat('Delivered', broadcast.deliveredCount.toString(), Colors.green),
              _buildBigStat('Opened', broadcast.openedCount.toString(), Colors.orange),
              _buildBigStat('Failed', (broadcast.totalSent - broadcast.deliveredCount).toString(), Colors.red),
              _buildBigStat('CTR', '${broadcast.ctrPct}%', Colors.purple),
              _buildBigStat('Reach', '${(deliveryRate * 100).toInt()}%', Colors.blueGrey),
            ],
          ),
          
          const SizedBox(height: 32),
          const Text('LIVE DELIVERY BREAKDOWN', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.blueGrey, letterSpacing: 1)),
          const SizedBox(height: 16),
          _buildChannelStat('Mobile App (Push)', deliveryRate),
          
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildBigStat(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
      ],
    );
  }

  Widget _buildChannelStat(String channel, double progress) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(channel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              Text('${(progress * 100).toInt()}% delivered', style: const TextStyle(fontSize: 10, color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.grey.shade100,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
            minHeight: 4,
          ),
        ],
      ),
    );
  }
}
