import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bhojan_app_bar.dart';
import '../../auth/providers/auth_provider.dart';
import '../../discovery/models/vendor_card_model.dart';
import '../../discovery/providers/location_provider.dart';
import '../../discovery/services/discovery_service.dart';
import '../../discovery/utils/discovery_context.dart';
import '../providers/recurring_orders_provider.dart';
import '../services/recurring_order_service.dart';

class RecurringOrderSetupScreen extends ConsumerStatefulWidget {
  const RecurringOrderSetupScreen({super.key});

  @override
  ConsumerState<RecurringOrderSetupScreen> createState() => _RecurringOrderSetupScreenState();
}

class _RecurringOrderSetupScreenState extends ConsumerState<RecurringOrderSetupScreen> {
  List<VendorCardModel> _vendors = const [];
  String? _selectedVendorId;
  String? _tenantId;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _screenError;

  final List<_RecurringMenuItem> _availableItems = [];

  String _selectedFrequency = 'Daily';
  final List<String> _frequencies = ['Daily', 'Weekdays', 'Custom'];
  final Set<int> _selectedWeekdays = {1, 2, 3, 4, 5}; // Mon-Fri
  DateTime _startDate = DateTime.now();
  TimeOfDay _selectedTime = const TimeOfDay(hour: 12, minute: 30);

  @override
  void initState() {
    super.initState();
    _loadVendorsAndMenu();
  }

  Future<void> _loadVendorsAndMenu() async {
    setState(() {
      _isLoading = true;
      _screenError = null;
    });
    try {
      final user = ref.read(authNotifierProvider).user;
      final loc = ref.read(locationNotifierProvider).savedLocation;
      final tenantId = discoveryTenantId(user, loc);
      final siteId = discoverySiteId(user, loc);
      if (tenantId.isEmpty || siteId.isEmpty) {
        throw Exception('Please select your office location first.');
      }
      _tenantId = tenantId;

      final discovery = ref.read(discoveryServiceProvider);
      final vendors = await discovery.getVendors(
        tenantId: tenantId,
        siteId: siteId,
      );
      if (vendors.isEmpty) {
        throw Exception('No vendors available for this location.');
      }

      _vendors = vendors;
      _selectedVendorId ??= vendors.first.vendorProfileId;
      await _loadItemsForSelectedVendor();
      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _screenError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _loadItemsForSelectedVendor() async {
    final selectedVendorId = _selectedVendorId;
    final tenantId = _tenantId;
    if (selectedVendorId == null || tenantId == null) return;
    final discovery = ref.read(discoveryServiceProvider);
    final menu = await discovery.getVendorMenu(
      vendorProfileId: selectedVendorId,
      tenantId: tenantId,
    );
    _availableItems
      ..clear()
      ..addAll(
        menu.categories
            .expand((c) => c.items)
            .where((item) => item.isAvailable && item.isActive)
            .map(
              (item) => _RecurringMenuItem(
                menuItemId: item.id,
                name: item.name,
                price: item.basePrice,
              ),
            ),
      );
    if (_availableItems.isNotEmpty && _availableItems.every((e) => e.qty == 0)) {
      _availableItems.first.qty = 1;
    }
  }

  String? get _selectedVendorName {
    final id = _selectedVendorId;
    if (id == null) return null;
    final match = _vendors.where((v) => v.vendorProfileId == id);
    if (match.isEmpty) return null;
    return match.first.businessName;
  }

  Future<void> _submitRecurringOrder() async {
    if (_isSubmitting) return;
    final tenantId = _tenantId;
    final vendorId = _selectedVendorId;
    if (tenantId == null || vendorId == null) return;

    final selectedItems = _availableItems.where((i) => i.qty > 0).toList();
    if (selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one item.')),
      );
      return;
    }

    final frequency = switch (_selectedFrequency) {
      'Daily' => 'DAILY',
      'Weekdays' => 'WEEKDAYS',
      _ => 'WEEKLY',
    };
    final days = frequency == 'DAILY'
        ? <int>[1, 2, 3, 4, 5, 6, 7]
        : (frequency == 'WEEKDAYS' ? <int>[1, 2, 3, 4, 5] : _selectedWeekdays.toList()..sort());
    if (frequency == 'WEEKLY' && days.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one weekday for custom schedule.')),
      );
      return;
    }

    final firstRunLocal = DateTime(
      _startDate.year,
      _startDate.month,
      _startDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    final payload = <String, dynamic>{
      'vendor_profile_id': vendorId,
      'tenant_id': tenantId,
      'delivery_time_slot': null,
      'first_run_at': firstRunLocal.toUtc().toIso8601String(),
      'items': selectedItems
          .map((i) => {
                'menu_item_id': i.menuItemId,
                'variant_id': null,
                'quantity': i.qty,
                'addon_ids': <String>[],
              })
          .toList(),
      'frequency': frequency,
      'days': days,
      'start_date': DateFormat('yyyy-MM-dd').format(_startDate),
      'delivery_type': 'DINE_IN',
      'delivery_address': null,
      'notes': null,
    };

    setState(() => _isSubmitting = true);
    try {
      await ref.read(recurringOrderServiceProvider).create(payload);
      if (!mounted) return;
      ref.invalidate(recurringOrdersProvider);
      context.pushReplacement('/recurring-orders');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recurring order created.')),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final msg = e.response?.data is Map
          ? (e.response?.data['message']?.toString() ??
              (e.response?.data as Map)['error']?.toString() ??
              e.message)
          : e.message;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg ?? 'Could not create recurring order')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFFAF9F6),
        appBar: BhojanAppBar(title: 'Recurring Order'),
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_screenError != null) {
      return Scaffold(
        backgroundColor: const Color(0xFFFAF9F6),
        appBar: const BhojanAppBar(title: 'Recurring Order'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_screenError!, textAlign: TextAlign.center, style: AppTextStyles.bodyMedium),
                const SizedBox(height: 12),
                ElevatedButton(onPressed: _loadVendorsAndMenu, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F6),
      appBar: const BhojanAppBar(title: 'Recurring Order'),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _buildSectionTitle('Vendor'),
                const SizedBox(height: 12),
                _buildVendorSelector(),
                const SizedBox(height: 24),

                _buildSectionTitle('Items'),
                const SizedBox(height: 12),
                _buildItemSelector(),
                const SizedBox(height: 24),

                _buildSectionTitle('Frequency'),
                const SizedBox(height: 12),
                _buildFrequencySelector(),
                
                if (_selectedFrequency == 'Custom' || _selectedFrequency == 'Weekdays') ...[
                  const SizedBox(height: 24),
                  _buildSectionTitle('Select Days'),
                  const SizedBox(height: 12),
                  _buildWeekdaySelector(),
                ],

                const SizedBox(height: 24),
                _buildSectionTitle('Schedule'),
                const SizedBox(height: 12),
                _buildDateTimePickers(),

                const SizedBox(height: 32),
                _buildPreviewCard(),
              ],
            ),
          ),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _buildFrequencySelector() {
    return Wrap(
      spacing: 10,
      children: _frequencies.map((f) {
        final isSelected = _selectedFrequency == f;
        return ChoiceChip(
          label: Text(f),
          selected: isSelected,
          onSelected: (val) {
            if (val) setState(() => _selectedFrequency = f);
          },
          selectedColor: AppColors.primary,
          labelStyle: GoogleFonts.manrope(
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : Colors.grey.shade700,
          ),
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: isSelected ? AppColors.primary : Colors.grey.shade300),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildWeekdaySelector() {
    final days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (index) {
        final dayIndex = index + 1;
        final isSelected = _selectedWeekdays.contains(dayIndex);
        return GestureDetector(
          onTap: () {
            setState(() {
              if (isSelected) {
                _selectedWeekdays.remove(dayIndex);
              } else {
                _selectedWeekdays.add(dayIndex);
              }
            });
          },
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isSelected ? AppColors.primary : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: isSelected ? AppColors.primary : Colors.grey.shade300),
            ),
            alignment: Alignment.center,
            child: Text(
              days[index],
              style: GoogleFonts.manrope(
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : Colors.grey.shade700,
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDateTimePickers() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          _buildPickerRow(
            Icons.calendar_today_outlined,
            'Start Date',
            DateFormat('MMM dd, yyyy').format(_startDate),
            () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _startDate,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (picked != null) setState(() => _startDate = picked);
            },
          ),
          const Divider(height: 24),
          _buildPickerRow(
            Icons.access_time,
            'Pickup Time',
            _selectedTime.format(context),
            () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: _selectedTime,
              );
              if (picked != null) setState(() => _selectedTime = picked);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPickerRow(IconData icon, String label, String value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Text(label, style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600)),
          const Spacer(),
          Text(
            value,
            style: AppTextStyles.labelLarge.copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, size: 16, color: Colors.grey),
        ],
      ),
    );
  }

  Widget _buildPreviewCard() {
    final selectedItemsCount = _availableItems.where((i) => i.qty > 0).length;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F4EE),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Preview Summary',
            style: AppTextStyles.labelLarge.copyWith(color: const Color(0xFF004D2C)),
          ),
          const SizedBox(height: 12),
          Text(
            'Your order for $selectedItemsCount items from ${_selectedVendorName ?? 'selected vendor'} '
            'will be placed $_selectedFrequency at ${_selectedTime.format(context)} '
            'starting from ${DateFormat('MMM dd').format(_startDate)}.',
            style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade700, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildVendorSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedVendorId,
          isExpanded: true,
          items: _vendors
              .map((v) => DropdownMenuItem(value: v.vendorProfileId, child: Text(v.businessName)))
              .toList(),
          onChanged: (val) async {
            if (val == null) return;
            setState(() {
              _selectedVendorId = val;
              _isLoading = true;
            });
            try {
              await _loadItemsForSelectedVendor();
              if (!mounted) return;
              setState(() => _isLoading = false);
            } catch (e) {
              if (!mounted) return;
              setState(() {
                _isLoading = false;
                _screenError = e.toString().replaceFirst('Exception: ', '');
              });
            }
          },
        ),
      ),
    );
  }

  Widget _buildItemSelector() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: _availableItems.map((item) {
          return Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: AppTextStyles.labelLarge),
                      Text('₹${item.price.toStringAsFixed(2)}', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey)),
                    ],
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                      onPressed: item.qty > 0 ? () => setState(() => item.qty--) : null,
                    ),
                    Text('${item.qty}', style: AppTextStyles.labelLarge),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, size: 20, color: AppColors.primary),
                      onPressed: () => setState(() => item.qty++),
                    ),
                  ],
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: EdgeInsets.only(
        left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).padding.bottom + 20
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -4))],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: _isSubmitting ? null : _submitRecurringOrder,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 0,
          ),
          child: Text(
            _isSubmitting ? 'Creating...' : 'Create Recurring Order',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
      ),
    );
  }
}

class _RecurringMenuItem {
  final String menuItemId;
  final String name;
  final double price;
  int qty = 0;

  _RecurringMenuItem({
    required this.menuItemId,
    required this.name,
    required this.price,
  });
}
