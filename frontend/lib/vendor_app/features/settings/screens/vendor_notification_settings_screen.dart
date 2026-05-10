import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/ops_app_bar.dart';
import 'package:bhojan_frontend/vendor_app/features/settings/providers/vendor_notification_prefs_provider.dart';

/// NOTIF-V01 — Order alert configuration (push, sound, volume, repeat, per-event toggles).
class VendorNotificationSettingsScreen extends ConsumerStatefulWidget {
  const VendorNotificationSettingsScreen({super.key});

  @override
  ConsumerState<VendorNotificationSettingsScreen> createState() =>
      _VendorNotificationSettingsScreenState();
}

class _VendorNotificationSettingsScreenState
    extends ConsumerState<VendorNotificationSettingsScreen> {
  static const List<int> _repeatChoices = [30, 60, 120, 300];

  String _repeatLabel(int seconds) {
    if (seconds < 60) return '$seconds seconds';
    if (seconds == 60) return '1 minute';
    return '${seconds ~/ 60} minutes';
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() =>
        ref.read(vendorNotificationPrefsNotifierProvider.notifier).load(),);
  }

  Future<void> _save() async {
    final ok = await ref.read(vendorNotificationPrefsNotifierProvider.notifier).save();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Notification settings saved' : 'Could not save settings',
        ),
        backgroundColor: ok ? Colors.green : AppColors.error,
      ),
    );
  }

  Future<void> _testAlert() async {
    final msg = await ref
        .read(vendorNotificationPrefsNotifierProvider.notifier)
        .sendTestPush();
    if (!mounted) return;
    if (msg == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Test notification sent'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(vendorNotificationPrefsNotifierProvider);
    final notifier = ref.read(vendorNotificationPrefsNotifierProvider.notifier);

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: const OpsAppBar(title: 'Notification Settings'),
      body: prefs.loading && !prefs.saving
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: notifier.load,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Order alert configuration',
                        style: AppTextStyles.headlineSmall,),
                    const SizedBox(height: 8),
                    Text(
                      'NOTIF-V01 — Push, sound, volume, repeat, and which events notify you.',
                      style: AppTextStyles.bodyMedium
                          .copyWith(color: Colors.grey.shade600),
                    ),
                    if (prefs.errorMessage != null) ...[
                      const SizedBox(height: 16),
                      Material(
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
                                  prefs.errorMessage!,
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
                    ],
                    const SizedBox(height: 24),

                    _card(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Push notifications',
                                    style: AppTextStyles.labelLarge,),
                                const SizedBox(height: 4),
                                Text(
                                  prefs.pushEnabled ? 'Enabled' : 'Disabled',
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: prefs.pushEnabled
                                        ? Colors.green
                                        : AppColors.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: prefs.pushEnabled,
                            onChanged: notifier.setPushEnabled,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                    _card(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Alert sound',
                                    style: AppTextStyles.labelLarge,),
                                const SizedBox(height: 4),
                                Text(
                                  prefs.soundEnabled
                                      ? 'Sound on'
                                      : 'Silent (visual only)',
                                  style: AppTextStyles.labelMedium
                                      .copyWith(color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: prefs.soundEnabled,
                            onChanged: notifier.setSoundEnabled,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                    _card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Alert volume',
                                  style: AppTextStyles.labelLarge,),
                              Text(
                                '${prefs.volumeLevel}%',
                                style: AppTextStyles.labelLarge
                                    .copyWith(color: AppColors.primary),
                              ),
                            ],
                          ),
                          Slider.adaptive(
                            value: prefs.volumeLevel.toDouble(),
                            min: 0,
                            max: 100,
                            divisions: 20,
                            label: '${prefs.volumeLevel}%',
                            activeColor: AppColors.primary,
                            onChanged: (v) =>
                                notifier.setVolumeLevel(v.round()),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),
                    _card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Repeat interval',
                              style: AppTextStyles.labelLarge,),
                          const SizedBox(height: 4),
                          Text(
                            'Re-alert if an order is not accepted (seconds).',
                            style: AppTextStyles.labelMedium
                                .copyWith(color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _repeatChoices.map((sec) {
                              final selected =
                                  prefs.repeatIntervalSeconds == sec;
                              return ChoiceChip(
                                label: Text(_repeatLabel(sec)),
                                selected: selected,
                                onSelected: (_) =>
                                    notifier.setRepeatSeconds(sec),
                                selectedColor:
                                    AppColors.primary.withValues(alpha: 0.15),
                                labelStyle: TextStyle(
                                  color: selected
                                      ? AppColors.primary
                                      : Colors.black87,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),
                    Text('Notify me about',
                        style: AppTextStyles.headlineSmall,),
                    const SizedBox(height: 12),

                    _toggleCard(
                      title: 'New orders',
                      subtitle: 'When a customer places an order',
                      value: prefs.newOrder,
                      onChanged: notifier.setNewOrder,
                    ),
                    _toggleCard(
                      title: 'Cancelled orders',
                      subtitle: 'When an order is cancelled',
                      value: prefs.orderCancelled,
                      onChanged: notifier.setOrderCancelled,
                    ),
                    _toggleCard(
                      title: 'Order ready',
                      subtitle: 'Status updates for pickup / delivery',
                      value: prefs.orderReady,
                      onChanged: notifier.setOrderReady,
                    ),
                    _toggleCard(
                      title: 'Low stock',
                      subtitle: 'Inventory alerts',
                      value: prefs.lowStock,
                      onChanged: notifier.setLowStock,
                    ),
                    _toggleCard(
                      title: 'Daily summary',
                      subtitle: 'End-of-day overview',
                      value: prefs.dailySummary,
                      onChanged: notifier.setDailySummary,
                    ),

                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: prefs.saving ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: prefs.saving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Save settings',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: prefs.saving ? null : _testAlert,
                        icon: const Icon(Icons.notifications_active_outlined),
                        label: const Text('Send test alert'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.grey.shade800,
                          side: BorderSide(color: Colors.grey.shade300),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _toggleCard({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _card(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: AppTextStyles.labelMedium
                        .copyWith(color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            Switch.adaptive(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
