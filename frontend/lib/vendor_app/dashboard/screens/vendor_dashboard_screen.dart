import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../auth/providers/vendor_auth_provider.dart';
import '../../menu/providers/vendor_menu_provider.dart';
import '../../features/orders/providers/vendor_orders_provider.dart';
import '../../features/orders/models/vendor_order_model.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/widgets/reject_order_modal.dart';

class VendorDashboardScreen extends ConsumerWidget {
  const VendorDashboardScreen({super.key});

  String _initialsFromName(String value) {
    final parts = value.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'V';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(vendorAuthNotifierProvider);
    final businessName = state.profile?.businessName?.trim().isNotEmpty == true
        ? state.profile!.businessName!.trim()
        : 'Vendor Outlet';
    final initials = _initialsFromName(businessName);

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.textPrimary,
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.eco, color: Colors.white, size: 24),
            const SizedBox(width: 8),
            Text('BHOJAN', style: AppTextStyles.headlineSmall.copyWith(color: Colors.white, letterSpacing: 1.2)),
          ],
        ),
        actions: [
          GestureDetector(
            onTap: () => context.push('/vendor/profile'),
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                child: Text(
                  initials,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Greeting
            Text('Good Morning, $businessName', style: AppTextStyles.headlineMedium),
            const SizedBox(height: 12),
            
            // Outlet Status Pill
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.secondary, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Text('Your outlet is currently OPEN', style: AppTextStyles.labelMedium.copyWith(color: AppColors.primary)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Quick Actions
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  _buildQuickActionCard(Icons.receipt_long, 'Live Orders', onTap: () => context.push('/vendor/orders')),
                  const SizedBox(width: 12),
                  _buildQuickActionCard(Icons.kitchen, 'Kitchen Board', onTap: () => context.push('/vendor/kitchen')),
                  const SizedBox(width: 12),
                  _buildQuickActionCard(Icons.summarize, 'Batch Summary', onTap: () => context.push('/vendor/kitchen/batch')),
                  const SizedBox(width: 12),
                  _buildQuickActionCard(Icons.inventory, 'Bulk Orders', onTap: () => context.push('/vendor/bulk-orders')),
                  const SizedBox(width: 12),
                  _buildQuickActionCard(Icons.auto_awesome_motion, 'Subscriptions', onTap: () => context.push('/vendor/subscriptions')),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Active Orders
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Active Orders', style: AppTextStyles.headlineSmall),
                GestureDetector(
                  onTap: () => context.push('/vendor/orders'),
                  child: Text('View All', style: AppTextStyles.labelMedium.copyWith(color: AppColors.primary)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            
            // Order Cards
            ...ref.watch(vendorOrdersProvider).when(
              data: (ordersState) {
                final activeOrders = ordersState.orders.where((o) => 
                  o.status != OpsOrderStatus.completed && 
                  o.status != OpsOrderStatus.cancelled && 
                  o.status != OpsOrderStatus.rejected
                ).take(3).toList();
                
                if (activeOrders.isEmpty) {
                  return [const Text('No active orders right now.')];
                }

                return activeOrders.map((o) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: _buildOrderCard(
                      context, 
                      '#${o.id}', 
                      '${o.itemsCount} items (${o.orderType})', 
                      '₹${o.amount.toStringAsFixed(0)}', 
                      o.status.name.toUpperCase(), 
                      _getStatusColor(o.status), 
                      onAccept: o.status == OpsOrderStatus.placed ? () => ref.read(vendorOrdersProvider.notifier).acceptOrder(o.id) : null,
                      onReject: o.status == OpsOrderStatus.placed
                          ? () => showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              useRootNavigator: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => RejectOrderModal(
                                onConfirm: (reason) async {
                                  final ok = await ref
                                      .read(vendorOrdersProvider.notifier)
                                      .rejectOrderWithFeedback(o.id, reason: reason);
                                  if (!ok && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Failed to reject order. Please try again.'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                },
                              ),
                            )
                          : null,
                    ),
                  );
                }).toList();
              },
              loading: () => [const CircularProgressIndicator()],
              error: (_, __) => [const Text('Error loading orders')],
            ),
            
            const SizedBox(height: 32),

            // Business Health
            Text('Business Health', style: AppTextStyles.headlineSmall),
            const SizedBox(height: 16),
            const _BusinessHealthBlock(),
            const SizedBox(height: 32),

            // Analytics placeholder
            Text('Analytics', style: AppTextStyles.headlineSmall),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.bar_chart, color: Colors.grey.shade400, size: 32),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Analytics', style: AppTextStyles.labelLarge.copyWith(color: Colors.grey.shade500)),
                        const SizedBox(height: 4),
                        Text('Coming soon — detailed performance insights', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade400)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Top Sellers
            Text('TOP SELLERS THIS WEEK', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade600)),
            const SizedBox(height: 16),
            _buildTopSeller('Masala Dosa', '124 sold', Icons.restaurant_menu),
            const SizedBox(height: 12),
            _buildTopSeller('Filter Coffee', '98 sold', Icons.local_cafe),
            
            const SizedBox(height: 24),
            
            // Support Link
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.help, color: AppColors.primary),
                  const SizedBox(width: 12),
                  Text('Bhojan Support', style: AppTextStyles.bodyLarge),
                  const Spacer(),
                  const Icon(Icons.chevron_right, color: Colors.grey),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionCard(IconData icon, String label, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 110, // Fixed width for scrollable row
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(height: 8),
            Text(label, style: AppTextStyles.labelMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(OpsOrderStatus status) {
    switch (status) {
      case OpsOrderStatus.placed: return Colors.blue.shade600;
      case OpsOrderStatus.accepted: return Colors.indigo.shade600;
      case OpsOrderStatus.preparing: return Colors.orange.shade600;
      case OpsOrderStatus.ready: return Colors.green.shade600;
      case OpsOrderStatus.completed: return Colors.grey.shade600;
      case OpsOrderStatus.cancelled:
      case OpsOrderStatus.rejected: return Colors.red.shade600;
    }
  }

  Widget _buildOrderCard(BuildContext context, String id, String items, String price, String status, Color statusColor, {VoidCallback? onAccept, VoidCallback? onReject}) {
    final orderId = id.replaceAll('#', '');
    return InkWell(
      onTap: () => context.push('/vendor/orders/$orderId'),
      borderRadius: BorderRadius.circular(16),
      child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border(left: BorderSide(color: statusColor, width: 4)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(id, style: AppTextStyles.headlineSmall),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: status == 'READY' ? 1.0 : 0.8), // Using withValues as requested in flutter
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(status, style: AppTextStyles.labelMedium.copyWith(color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(items, style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade700)),
              ),
              Text(price, style: AppTextStyles.headlineMedium.copyWith(color: AppColors.primary)),
            ],
          ),
          if (onAccept != null || onReject != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                if (onReject != null)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onReject,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Reject'),
                    ),
                  ),
                if (onReject != null && onAccept != null) const SizedBox(width: 12),
                if (onAccept != null)
                  Expanded(
                    child: ElevatedButton(
                      onPressed: onAccept,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        elevation: 0,
                      ),
                      child: const Text('Accept', style: TextStyle(color: Colors.white)),
                    ),
                  ),
              ],
            ),
          ]
        ],
      ),
      ),
    );
  }

  Widget _buildHealthStat(String label, String value, IconData? icon) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade600), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(value, style: AppTextStyles.headlineMedium.copyWith(color: AppColors.primary)),
              if (icon != null) ...[
                const SizedBox(width: 4),
                Icon(icon, color: AppColors.primary, size: 20),
              ]
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(width: 1, height: 40, color: Colors.grey.shade200);
  }

  Widget _buildTopSeller(String name, String sold, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 5)],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.neutral, borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: AppColors.primary),
          ),
          const SizedBox(width: 16),
          Expanded(child: Text(name, style: AppTextStyles.bodyLarge)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: AppColors.neutral, borderRadius: BorderRadius.circular(20)),
            child: Text(sold, style: AppTextStyles.labelMedium),
          ),
        ],
      ),
    );
  }
}

class _BusinessHealthBlock extends ConsumerStatefulWidget {
  const _BusinessHealthBlock();

  @override
  ConsumerState<_BusinessHealthBlock> createState() => _BusinessHealthBlockState();
}

class _BusinessHealthBlockState extends ConsumerState<_BusinessHealthBlock> {
  bool _isLoading = true;
  double _rating = 0.0;
  int _activePromos = 0;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final summary = await ref.read(vendorMenuApiProvider).getRatingSummary();
      _rating = (summary['avg_rating'] as num?)?.toDouble() ?? 0.0;
      
      final promos = await ref.read(vendorMenuApiProvider).getPromotions();
      _activePromos = promos.where((p) => p['status'] == 'ACTIVE').length;
    } catch (e) {
      // Ignore errors for dashboard stats
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildHealthStat(String label, String value, IconData? icon) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade600), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(value, style: AppTextStyles.headlineMedium.copyWith(color: AppColors.primary)),
              if (icon != null) ...[
                const SizedBox(width: 4),
                Icon(icon, color: AppColors.primary, size: 20),
              ]
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(width: 1, height: 40, color: Colors.grey.shade200);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Container(
        height: 100,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(color: AppColors.primary),
      );
    }
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: Row(
        children: [
          _buildHealthStat('Rating', _rating > 0 ? _rating.toStringAsFixed(1) : '-', Icons.star),
          _buildDivider(),
          _buildHealthStat('Prep Time', '12m', null), // Mock as we don't have prep time API yet
          _buildDivider(),
          _buildHealthStat('Active\nPromos', '$_activePromos', null),
        ],
      ),
    );
  }
}

