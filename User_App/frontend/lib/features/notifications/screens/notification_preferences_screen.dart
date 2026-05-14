import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bhojan_app_bar.dart';
import '../providers/notification_preferences_provider.dart';
import '../services/notification_service.dart';

class NotificationPreferencesScreen extends ConsumerStatefulWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  ConsumerState<NotificationPreferencesScreen> createState() => _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState extends ConsumerState<NotificationPreferencesScreen> {
  bool _isDirty = false;

  void _onToggle() {
    setState(() => _isDirty = true);
  }

  @override
  Widget build(BuildContext context) {
    final prefState = ref.watch(notificationPreferencesProvider);
    final pref = prefState.pref;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F6),
      appBar: const BhojanAppBar(title: 'Notification preferences'),
      body: Column(
        children: [
          Expanded(
            child: prefState.isLoading
                ? const Center(child: CircularProgressIndicator())
                : pref == null
                    ? Center(
                        child: Text(
                          prefState.error ?? 'Failed to load preferences',
                          style: AppTextStyles.bodyMedium,
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          _buildSection('Push Notifications', [
                            _buildToggle('Order Updates', pref.pushOrderUpdates, (v) {
                              _updatePref(pref.copyWith(pushOrderUpdates: v));
                            }),
                            _buildToggle('Promotions & Offers', pref.pushPromotions, (v) {
                              _updatePref(pref.copyWith(pushPromotions: v));
                            }),
                            _buildToggle('Broadcasts & System', pref.pushBroadcasts, (v) {
                              _updatePref(pref.copyWith(pushBroadcasts: v));
                            }),
                          ]),
                          const SizedBox(height: 24),
                          _buildSection('Email Notifications', [
                            _buildToggle('Order Updates', pref.emailOrderUpdates, (v) {
                              _updatePref(pref.copyWith(emailOrderUpdates: v));
                            }),
                            _buildToggle('Email Digest', pref.emailDigest, (v) {
                              _updatePref(pref.copyWith(emailDigest: v));
                            }),
                          ]),
                          const SizedBox(height: 24),
                          _buildSection('SMS Notifications', [
                            _buildToggle('Order Updates', pref.smsOrderUpdates, (v) {
                              _updatePref(pref.copyWith(smsOrderUpdates: v));
                            }),
                          ]),
                        ],
                      ),
          ),
          _buildFooter(isSaving: prefState.isSaving),
        ],
      ),
    );
  }

  void _updatePref(NotificationPref pref) {
    ref.read(notificationPreferencesProvider.notifier).updateLocal(pref);
    _onToggle();
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildToggle(String label, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      title: Text(label, style: AppTextStyles.bodyMedium),
      activeThumbColor: AppColors.primary,
      contentPadding: EdgeInsets.zero,
    );
  }

  Widget _buildFooter({required bool isSaving}) {
    return Container(
      padding: EdgeInsets.only(
          left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).padding.bottom + 20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -4))],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: _isDirty && !isSaving
              ? () async {
                  final ok = await ref.read(notificationPreferencesProvider.notifier).save();
                  if (!mounted) return;
                  if (ok) {
                    setState(() => _isDirty = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Preferences saved successfully')),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Failed to save preferences')),
                    );
                  }
                }
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 0,
          ),
          child: Text(
            isSaving ? 'Saving...' : 'Save Changes',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
      ),
    );
  }
}

extension on NotificationPref {
  NotificationPref copyWith({
    bool? pushOrderUpdates,
    bool? emailOrderUpdates,
    bool? smsOrderUpdates,
    bool? pushPromotions,
    bool? pushBroadcasts,
    bool? emailDigest,
  }) {
    return NotificationPref(
      pushOrderUpdates: pushOrderUpdates ?? this.pushOrderUpdates,
      emailOrderUpdates: emailOrderUpdates ?? this.emailOrderUpdates,
      smsOrderUpdates: smsOrderUpdates ?? this.smsOrderUpdates,
      pushPromotions: pushPromotions ?? this.pushPromotions,
      pushBroadcasts: pushBroadcasts ?? this.pushBroadcasts,
      emailDigest: emailDigest ?? this.emailDigest,
    );
  }
}
