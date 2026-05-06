import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/ops_app_bar.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/providers/vendor_orders_provider.dart';

class VendorOrderLimitsScreen extends ConsumerStatefulWidget {
  const VendorOrderLimitsScreen({super.key});

  @override
  ConsumerState<VendorOrderLimitsScreen> createState() => _VendorOrderLimitsScreenState();
}

class _VendorOrderLimitsScreenState extends ConsumerState<VendorOrderLimitsScreen> {
  late int _maxPerHour;
  late int _maxParallel;
  late bool _isAccepting;
  
  bool _isDirty = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(vendorOrdersProvider).value;
    if (state != null) {
      _maxPerHour = state.maxOrdersPerHour;
      _maxParallel = state.maxParallelPreparing;
      _isAccepting = state.isAcceptingOrders;
    } else {
      _maxPerHour = 50;
      _maxParallel = 10;
      _isAccepting = true;
    }
  }

  void _onChanged() {
    final state = ref.read(vendorOrdersProvider).value;
    if (state == null) return;
    
    final dirty = _maxPerHour != state.maxOrdersPerHour || 
                  _maxParallel != state.maxParallelPreparing ||
                  _isAccepting != state.isAcceptingOrders;
    
    if (dirty != _isDirty) {
      setState(() => _isDirty = dirty);
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    
    await ref.read(vendorOrdersProvider.notifier).updateOrderLimits(
      maxPerHour: _maxPerHour,
      maxParallel: _maxParallel,
    );
    
    if (_isAccepting != ref.read(vendorOrdersProvider).value?.isAcceptingOrders) {
      await ref.read(vendorOrdersProvider.notifier).toggleAcceptingOrders(_isAccepting);
    }

    if (mounted) {
      setState(() {
        _isSaving = false;
        _isDirty = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order limits updated successfully'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: const OpsAppBar(title: 'Order Limits'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Operational Throttle', style: AppTextStyles.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Control the flow of incoming orders to match your kitchen capacity.',
              style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            
            // Accepting Toggle
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Accepting Orders', style: AppTextStyles.labelLarge),
                      const SizedBox(height: 4),
                      Text(
                        _isAccepting ? 'Orders are live' : 'Orders are paused',
                        style: AppTextStyles.labelMedium.copyWith(color: _isAccepting ? Colors.green : AppColors.error, fontSize: 11),
                      ),
                    ],
                  ),
                  Switch.adaptive(
                    value: _isAccepting,
                    onChanged: (val) {
                      setState(() => _isAccepting = val);
                      _onChanged();
                    },
                    activeColor: Colors.green,
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Limit Sliders
            _buildSliderSection(
              title: 'Max Orders per Hour',
              subtitle: 'Limit total order volume across all types',
              value: _maxPerHour.toDouble(),
              min: 5,
              max: 200,
              divisions: 39,
              onChanged: (val) {
                setState(() => _maxPerHour = val.round());
                _onChanged();
              },
            ),
            
            const SizedBox(height: 24),
            
            _buildSliderSection(
              title: 'Max Parallel Preparing',
              subtitle: 'Limit items active in "Preparing" stage',
              value: _maxParallel.toDouble(),
              min: 1,
              max: 50,
              divisions: 49,
              onChanged: (val) {
                setState(() => _maxParallel = val.round());
                _onChanged();
              },
            ),
            
            const SizedBox(height: 48),
            
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: (_isDirty && !_isSaving) ? _save : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor: Colors.grey.shade300,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: _isSaving 
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Text('Save Changes', style: TextStyle(color: _isDirty ? Colors.white : Colors.grey.shade500, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliderSection({
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
                  Text(title, style: AppTextStyles.labelLarge),
                  const SizedBox(height: 4),
                  Text(subtitle, style: AppTextStyles.labelMedium.copyWith(color: Colors.grey, fontSize: 11)),
                ],
              ),
              Text(
                value.round().toString(),
                style: AppTextStyles.headlineSmall.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Slider.adaptive(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            activeColor: AppColors.primary,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
