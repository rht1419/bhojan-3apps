import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/ops_app_bar.dart';

class VendorNotificationSettingsScreen extends StatefulWidget {
  const VendorNotificationSettingsScreen({super.key});

  @override
  State<VendorNotificationSettingsScreen> createState() => _VendorNotificationSettingsScreenState();
}

class _VendorNotificationSettingsScreenState extends State<VendorNotificationSettingsScreen> {
  bool _pushEnabled = true;
  String _selectedSound = 'Digital Alert';
  double _volume = 0.8;
  String _repeatInterval = '1 minute';
  
  final List<String> _sounds = ['Digital Alert', 'Bell', 'Kitchen Bell', 'Standard Chirp', 'Whistle'];
  final List<String> _intervals = ['None', '30 seconds', '1 minute', '2 minutes', '5 minutes'];

  bool _isSaving = false;

  Future<void> _saveSettings() async {
    setState(() => _isSaving = true);
    // Simulated EP-143, EP-144
    await Future.delayed(const Duration(seconds: 1));
    if (mounted) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notification settings saved'), backgroundColor: Colors.green),
      );
    }
  }

  void _sendTestAlert() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.notifications_active, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text('Test Alert Dispatched: $_selectedSound')),
          ],
        ),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: const OpsAppBar(title: 'Notification Settings'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Alert Configuration', style: AppTextStyles.headlineSmall),
            const SizedBox(height: 8),
            Text('Never miss an order. Configure how you receive alerts.', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey)),
            const SizedBox(height: 32),
            
            // Master Toggle
            _buildSettingCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Push Notifications', style: AppTextStyles.labelLarge),
                      const SizedBox(height: 4),
                      Text(_pushEnabled ? 'Enabled' : 'Disabled', style: AppTextStyles.labelMedium.copyWith(color: _pushEnabled ? Colors.green : AppColors.error)),
                    ],
                  ),
                  Switch.adaptive(
                    value: _pushEnabled,
                    onChanged: (val) => setState(() => _pushEnabled = val),
                    activeColor: Colors.green,
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Sound Picker
            _buildSettingCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Notification Sound', style: AppTextStyles.labelLarge),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedSound,
                        isExpanded: true,
                        items: _sounds.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                        onChanged: (val) => setState(() => _selectedSound = val!),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Volume
            _buildSettingCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Alert Volume', style: AppTextStyles.labelLarge),
                      Text('${(_volume * 100).toInt()}%', style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Slider.adaptive(
                    value: _volume,
                    activeColor: AppColors.primary,
                    onChanged: (val) => setState(() => _volume = val),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Repeat Interval
            _buildSettingCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Repeat Interval', style: AppTextStyles.labelLarge),
                  const SizedBox(height: 4),
                  Text('Repeat sound if order is not accepted', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey)),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _intervals.map((interval) {
                      final isSelected = _repeatInterval == interval;
                      return ChoiceChip(
                        label: Text(interval),
                        selected: isSelected,
                        onSelected: (selected) {
                          if (selected) setState(() => _repeatInterval = interval);
                        },
                        selectedColor: AppColors.primary.withValues(alpha: 0.1),
                        labelStyle: TextStyle(color: isSelected ? AppColors.primary : Colors.black87),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 40),
            
            // Actions
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveSettings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: _isSaving 
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('Save Settings', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ),
            
            const SizedBox(height: 16),
            
            SizedBox(
              width: double.infinity,
              height: 56,
              child: OutlinedButton.icon(
                onPressed: _sendTestAlert,
                icon: const Icon(Icons.vibration),
                label: const Text('Send Test Alert'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.grey.shade700,
                  side: BorderSide(color: Colors.grey.shade300),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: child,
    );
  }
}
