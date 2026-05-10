import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/ops_app_bar.dart';
import 'package:bhojan_frontend/vendor_app/features/subscriptions/models/vendor_subscription_model.dart';
import 'package:bhojan_frontend/vendor_app/features/subscriptions/providers/vendor_subscriptions_provider.dart';

class VendorSubscriptionsScreen extends ConsumerWidget {
  const VendorSubscriptionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(vendorSubscriptionsProvider);
    final activeCount = state.subscriptions.where((s) => s.status == SubscriptionStatus.active).length;
    final dailyTotal = state.subscriptions
        .where((s) => s.status == SubscriptionStatus.active)
        .fold(0.0, (sum, s) => sum + s.dailyAmount);

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: OpsAppBar(
        title: 'Subscriptions',
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: state.isLoading
                ? null
                : () => ref
                    .read(vendorSubscriptionsProvider.notifier)
                    .loadSubscriptions(),
          ),
        ],
      ),
      body: state.isLoading && state.subscriptions.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => ref
                  .read(vendorSubscriptionsProvider.notifier)
                  .loadSubscriptions(),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                if (state.errorMessage != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                      child: Material(
                        color: AppColors.error.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline,
                                  color: AppColors.error, size: 22,),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  state.errorMessage!,
                                  style: const TextStyle(
                                    color: AppColors.error,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                // Summary Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: _buildSummaryHeader(activeCount, dailyTotal),
                  ),
                ),
                
                // List
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final sub = state.subscriptions[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16.0),
                          child: _SubscriptionCard(subscription: sub),
                        );
                      },
                      childCount: state.subscriptions.length,
                    ),
                  ),
                ),
                
                if (state.subscriptions.isEmpty && !state.isLoading)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          state.errorMessage == null
                              ? 'No active subscriptions yet.'
                              : 'Pull to refresh or tap reload.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyMedium
                              .copyWith(color: Colors.grey.shade600),
                        ),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
            ),
    );
  }

  Widget _buildSummaryHeader(int active, double amount) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.textPrimary,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10)],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ACTIVE SUBSCRIPTIONS', style: AppTextStyles.labelMedium.copyWith(fontSize: 10).copyWith(color: Colors.white.withValues(alpha: 0.6), letterSpacing: 1.2)),
              const SizedBox(height: 8),
              Text('$active Customers', style: AppTextStyles.headlineMedium.copyWith(color: Colors.white)),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('DAILY REVENUE', style: AppTextStyles.labelMedium.copyWith(fontSize: 10).copyWith(color: Colors.white.withValues(alpha: 0.6), letterSpacing: 1.2)),
              const SizedBox(height: 8),
              Text('₹${amount.toStringAsFixed(0)}', style: AppTextStyles.headlineMedium.copyWith(color: AppColors.primary)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubscriptionCard extends ConsumerWidget {
  final VendorSubscriptionModel subscription;
  const _SubscriptionCard({required this.subscription});

  Future<void> _handlePauseResume(BuildContext context, WidgetRef ref) async {
    if (subscription.status == SubscriptionStatus.active) {
      await _showPauseDialog(context, ref);
    } else {
      final ok = await ref
          .read(vendorSubscriptionsProvider.notifier)
          .resumeSubscription(subscription.id);
      if (context.mounted && !ok) {
        final err =
            ref.read(vendorSubscriptionsProvider).errorMessage ?? 'Resume failed';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _showPauseDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pause Subscription'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Are you sure you want to pause this subscription? Orders will stop until resumed.',),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'Reason (e.g. Customer out of town)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),),
          ElevatedButton(
            onPressed: () async {
              final ok = await ref
                  .read(vendorSubscriptionsProvider.notifier)
                  .pauseSubscription(subscription.id, controller.text);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (context.mounted && !ok) {
                final err = ref.read(vendorSubscriptionsProvider).errorMessage ??
                    'Pause failed';
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(err), backgroundColor: AppColors.error,),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Pause', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPaused = subscription.status == SubscriptionStatus.paused;
    final nextRunStr = DateFormat('MMM dd, hh:mm a').format(subscription.nextRun);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: isPaused ? Border.all(color: AppColors.error.withValues(alpha: 0.2)) : null,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(subscription.userAlias, style: AppTextStyles.headlineSmall),
                  const SizedBox(height: 4),
                  Text(subscription.id, style: AppTextStyles.labelMedium.copyWith(fontSize: 10).copyWith(color: Colors.grey)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isPaused ? AppColors.error.withValues(alpha: 0.1) : Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isPaused ? 'PAUSED' : 'ACTIVE',
                  style: AppTextStyles.labelMedium.copyWith(fontSize: 10).copyWith(
                    color: isPaused ? AppColors.error : Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildInfoRow(Icons.repeat, 'Frequency', subscription.frequency),
          const SizedBox(height: 8),
          _buildInfoRow(Icons.event_available, 'Next Run', nextRunStr),
          const SizedBox(height: 8),
          _buildInfoRow(Icons.restaurant, 'Items', subscription.items.join(', ')),
          
          if (isPaused && subscription.pauseReason != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(8)),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Reason: ${subscription.pauseReason}', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600))),
                ],
              ),
            ),
          ],
          
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _handlePauseResume(context, ref),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isPaused ? Colors.green : AppColors.error,
                    side: BorderSide(color: isPaused ? Colors.green : AppColors.error),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(isPaused ? 'Resume Subscription' : 'Pause Subscription'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade400),
        const SizedBox(width: 8),
        Text('$label:', style: AppTextStyles.labelMedium.copyWith(fontSize: 10).copyWith(color: Colors.grey.shade600)),
        const SizedBox(width: 6),
        Expanded(child: Text(value, style: AppTextStyles.bodyMedium, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
