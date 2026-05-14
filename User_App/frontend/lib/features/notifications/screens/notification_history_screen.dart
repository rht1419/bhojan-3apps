import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../orders/utils/order_display_utils.dart';
import '../providers/notifications_provider.dart';

class NotificationHistoryScreen extends ConsumerStatefulWidget {
  const NotificationHistoryScreen({super.key});

  @override
  ConsumerState<NotificationHistoryScreen> createState() => _NotificationHistoryScreenState();
}

class _NotificationHistoryScreenState extends ConsumerState<NotificationHistoryScreen> {
  String _selectedFilter = 'All';
  final List<String> _filters = ['All', 'Unread', 'Orders', 'Offers', 'System'];

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F6),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Notifications',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Notification preferences',
            icon: const Icon(Icons.tune, color: AppColors.primary),
            onPressed: () => context.push('/notification-preferences'),
          ),
          TextButton(
            onPressed: () => ref.read(notificationsProvider.notifier).markAllAsRead(),
            child: Text(
              'Mark all read',
              style: GoogleFonts.manrope(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text('Clear notifications?', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800)),
                  content: Text(
                    'This removes all notifications from this device list. You cannot undo this.',
                    style: GoogleFonts.manrope(fontSize: 14, color: Colors.grey.shade700),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text('Clear all', style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              );
              if (ok != true || !context.mounted) return;
              try {
                await ref.read(notificationsProvider.notifier).clearAll();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Notifications cleared')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Could not clear: $e')),
                  );
                }
              }
            },
            child: Text(
              'Clear all',
              style: GoogleFonts.manrope(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade700,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 12),
          _buildFilterChips(),
          const SizedBox(height: 12),
          Expanded(
            child: state.when(
              data: (notifications) => _buildList(notifications),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, __) => Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    e.toString(),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade700),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: _filters.map((f) {
          final isSelected = _selectedFilter == f;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(f),
              selected: isSelected,
              onSelected: (val) {
                if (val) setState(() => _selectedFilter = f);
              },
              selectedColor: AppColors.primary,
              labelStyle: GoogleFonts.manrope(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : Colors.grey.shade700,
              ),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: isSelected ? AppColors.primary : Colors.grey.shade300),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildList(List<BhojanNotification> allNotifications) {
    final filtered = allNotifications.where((n) {
      if (_selectedFilter == 'All') return true;
      if (_selectedFilter == 'Unread') return !n.isRead;
      if (_selectedFilter == 'Orders') return n.category == NotificationCategory.orders;
      if (_selectedFilter == 'Offers') return n.category == NotificationCategory.offers;
      if (_selectedFilter == 'System') return n.category == NotificationCategory.system;
      return true;
    }).toList();

    if (filtered.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.notifications_none, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text('No notifications found', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final n = filtered[index];
        return _buildNotificationItem(n);
      },
    );
  }

  Widget _buildNotificationItem(BhojanNotification n) {
    return GestureDetector(
      onTap: () {
        ref.read(notificationsProvider.notifier).markAsRead(n.id);
        if (n.broadcastId != null) {
          ref.read(notificationsProvider.notifier).markBroadcastOpened(n.broadcastId!);
        }
        if (n.deepLink != null) {
          context.push(n.deepLink!);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: n.isRead ? Colors.transparent : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: n.isRead ? Colors.grey.shade200 : AppColors.primary.withValues(alpha: 0.1)),
          boxShadow: n.isRead ? [] : [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10)],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _getCategoryColor(n.category).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(_getCategoryIcon(n.category), size: 20, color: _getCategoryColor(n.category)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        sanitizeNotificationOrderIds(n.title),
                        style: AppTextStyles.labelLarge.copyWith(
                          fontWeight: n.isRead ? FontWeight.w600 : FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      if (!n.isRead)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sanitizeNotificationOrderIds(n.body),
                    style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _formatTimestamp(n.timestamp),
                    style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade400, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getCategoryIcon(NotificationCategory cat) {
    switch (cat) {
      case NotificationCategory.orders: return Icons.shopping_bag_outlined;
      case NotificationCategory.offers: return Icons.local_offer_outlined;
      case NotificationCategory.system: return Icons.info_outline;
    }
  }

  Color _getCategoryColor(NotificationCategory cat) {
    switch (cat) {
      case NotificationCategory.orders: return AppColors.primary;
      case NotificationCategory.offers: return Colors.orange;
      case NotificationCategory.system: return Colors.blue;
    }
  }

  String _formatTimestamp(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return DateFormat('MMM dd, h:mm a').format(dt);
  }
}
