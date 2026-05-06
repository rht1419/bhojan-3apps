import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bhojan_app_bar.dart';

class NotificationPreferencesScreen extends ConsumerStatefulWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  ConsumerState<NotificationPreferencesScreen> createState() => _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState extends ConsumerState<NotificationPreferencesScreen> {
  // Push Toggles
  bool _pushOrders = true;
  bool _pushPromos = true;
  bool _pushSystem = true;

  // Email Toggles
  bool _emailOrders = true;
  bool _emailPromos = false;
  bool _emailSystem = true;

  // SMS Toggles
  bool _smsOrders = false;
  bool _smsPromos = false;
  bool _smsSystem = false;

  bool _isDirty = false;

  void _onToggle() {
    setState(() => _isDirty = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F6),
      appBar: const BhojanAppBar(title: 'Preferences'),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _buildSection('Push Notifications', [
                  _buildToggle('Order Updates', _pushOrders, (v) { setState(() => _pushOrders = v); _onToggle(); }),
                  _buildToggle('Promotions & Offers', _pushPromos, (v) { setState(() => _pushPromos = v); _onToggle(); }),
                  _buildToggle('System Notifications', _pushSystem, (v) { setState(() => _pushSystem = v); _onToggle(); }),
                ]),
                const SizedBox(height: 24),
                _buildSection('Email Notifications', [
                  _buildToggle('Order Summaries', _emailOrders, (v) { setState(() => _emailOrders = v); _onToggle(); }),
                  _buildToggle('Marketing Emails', _emailPromos, (v) { setState(() => _emailPromos = v); _onToggle(); }),
                  _buildToggle('Account Alerts', _emailSystem, (v) { setState(() => _emailSystem = v); _onToggle(); }),
                ]),
                const SizedBox(height: 24),
                _buildSection('SMS Notifications', [
                  _buildToggle('Urgent Order Alerts', _smsOrders, (v) { setState(() => _smsOrders = v); _onToggle(); }),
                  _buildToggle('SMS Marketing', _smsPromos, (v) { setState(() => _smsPromos = v); _onToggle(); }),
                  _buildToggle('Account Security', _smsSystem, (v) { setState(() => _smsSystem = v); _onToggle(); }),
                ]),
              ],
            ),
          ),
          _buildFooter(),
        ],
      ),
    );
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
      activeColor: AppColors.primary,
      contentPadding: EdgeInsets.zero,
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: EdgeInsets.only(
        left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).padding.bottom + 20
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4))],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: _isDirty ? () {
            setState(() => _isDirty = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Preferences saved successfully')),
            );
          } : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 0,
          ),
          child: Text(
            'Save Changes',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
      ),
    );
  }
}
