import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/bhojan_app_bar.dart';

class RecurringOrderSetupScreen extends ConsumerStatefulWidget {
  const RecurringOrderSetupScreen({super.key});

  @override
  ConsumerState<RecurringOrderSetupScreen> createState() => _RecurringOrderSetupScreenState();
}

class _RecurringOrderSetupScreenState extends ConsumerState<RecurringOrderSetupScreen> {
  String? _selectedVendor = 'The Green Bowl Co.';
  final List<String> _vendors = ['The Green Bowl Co.', 'Artisan Pasta Bar', 'Healthy Bites', 'Juice Factory'];
  
  final List<Map<String, dynamic>> _availableItems = [
    {'name': 'Cold Pressed Green Juice', 'price': 11.0, 'qty': 1},
    {'name': 'Avocado Chicken Salad', 'price': 14.50, 'qty': 0},
    {'name': 'Vegan Buddha Bowl', 'price': 14.50, 'qty': 0},
  ];

  String _selectedFrequency = 'Daily';
  final List<String> _frequencies = ['Daily', 'Weekly', 'Monthly', 'Custom'];
  final Set<int> _selectedWeekdays = {1, 2, 3, 4, 5}; // Mon-Fri
  DateTime _startDate = DateTime.now();
  TimeOfDay _selectedTime = const TimeOfDay(hour: 12, minute: 30);

  @override
  Widget build(BuildContext context) {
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
                
                if (_selectedFrequency == 'Custom' || _selectedFrequency == 'Weekly') ...[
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
    final selectedItemsCount = _availableItems.where((i) => i['qty'] > 0).length;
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
            'Your order for $selectedItemsCount items from $_selectedVendor will be placed $_selectedFrequency at ${_selectedTime.format(context)} starting from ${DateFormat('MMM dd').format(_startDate)}.',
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
          value: _selectedVendor,
          isExpanded: true,
          items: _vendors.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
          onChanged: (val) => setState(() => _selectedVendor = val),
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
                      Text(item['name'], style: AppTextStyles.labelLarge),
                      Text('₹${item['price'].toStringAsFixed(2)}', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey)),
                    ],
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                      onPressed: item['qty'] > 0 ? () => setState(() => item['qty']--) : null,
                    ),
                    Text('${item['qty']}', style: AppTextStyles.labelLarge),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, size: 20, color: AppColors.primary),
                      onPressed: () => setState(() => item['qty']++),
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
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4))],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton(
          onPressed: () {
            context.pushReplacement('/recurring-orders');
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 0,
          ),
          child: Text(
            'Create Recurring Order',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
      ),
    );
  }
}
