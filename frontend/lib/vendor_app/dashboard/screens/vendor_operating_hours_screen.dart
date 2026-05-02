import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../menu/providers/vendor_menu_provider.dart';

class VendorOperatingHoursScreen extends ConsumerStatefulWidget {
  const VendorOperatingHoursScreen({super.key});

  @override
  ConsumerState<VendorOperatingHoursScreen> createState() => _VendorOperatingHoursScreenState();
}

class DaySchedule {
  final int dayOfWeek; // 0=Mon, 1=Tue, ..., 6=Sun
  final String dayName;
  bool isClosed;
  TimeOfDay openTime;
  TimeOfDay closeTime;

  DaySchedule({
    required this.dayOfWeek,
    required this.dayName,
    this.isClosed = false,
    this.openTime = const TimeOfDay(hour: 9, minute: 0),
    this.closeTime = const TimeOfDay(hour: 22, minute: 0),
  });
}

class _VendorOperatingHoursScreenState extends ConsumerState<VendorOperatingHoursScreen> {
  bool _isLoading = true;
  bool _isSaving = false;

  final List<DaySchedule> _schedules = [
    DaySchedule(dayOfWeek: 0, dayName: 'Monday'),
    DaySchedule(dayOfWeek: 1, dayName: 'Tuesday'),
    DaySchedule(dayOfWeek: 2, dayName: 'Wednesday'),
    DaySchedule(dayOfWeek: 3, dayName: 'Thursday'),
    DaySchedule(dayOfWeek: 4, dayName: 'Friday'),
    DaySchedule(dayOfWeek: 5, dayName: 'Saturday'),
    DaySchedule(dayOfWeek: 6, dayName: 'Sunday', isClosed: true),
  ];

  @override
  void initState() {
    super.initState();
    _loadSchedules();
  }

  static TimeOfDay _parseIstHm(String? s) {
    if (s == null || s.length < 4) return const TimeOfDay(hour: 9, minute: 0);
    final parts = s.split(':');
    if (parts.length < 2) return const TimeOfDay(hour: 9, minute: 0);
    final h = int.tryParse(parts[0]) ?? 9;
    final m = int.tryParse(parts[1]) ?? 0;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  static String _formatIstHm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _loadSchedules() async {
    setState(() => _isLoading = true);
    if (AppConfig.useMockServices) {
      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    try {
      final rows = await ref.read(vendorMenuApiProvider).getHours();
      for (final row in rows) {
        final dow = (row['day_of_week'] as num?)?.toInt();
        if (dow == null || dow < 0 || dow > 6) continue;
        final s = _schedules[dow];
        s.isClosed = row['is_closed'] as bool? ?? false;
        s.openTime = _parseIstHm(row['open_time_ist']?.toString());
        s.closeTime = _parseIstHm(row['close_time_ist']?.toString());
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not load hours: $e', style: GoogleFonts.manrope()),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _saveHours() async {
    setState(() => _isSaving = true);

    final payload = _schedules.map((schedule) {
      return <String, dynamic>{
        'day_of_week': schedule.dayOfWeek,
        'is_closed': schedule.isClosed,
        if (!schedule.isClosed) ...{
          'open_time_ist': _formatIstHm(schedule.openTime),
          'close_time_ist': _formatIstHm(schedule.closeTime),
        },
      };
    }).toList();

    if (AppConfig.useMockServices) {
      await Future.delayed(const Duration(milliseconds: 400));
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hours saved (mock).'), backgroundColor: AppColors.primary),
        );
        context.pop();
      }
      return;
    }

    try {
      await ref.read(vendorMenuApiProvider).saveHours(payload);
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hours saved.'), backgroundColor: AppColors.primary),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save hours: $e', style: GoogleFonts.manrope()),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _pickTime(int dayIndex, bool isOpenTime) async {
    if (_schedules[dayIndex].isClosed) return;

    final initialTime = isOpenTime ? _schedules[dayIndex].openTime : _schedules[dayIndex].closeTime;
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        if (isOpenTime) {
          _schedules[dayIndex].openTime = picked;
        } else {
          _schedules[dayIndex].closeTime = picked;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text('Operating Hours', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    'Set your weekly operating schedule. Users will only see your menu when you are open.',
                    style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  color: Colors.white,
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _schedules.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100, indent: 24, endIndent: 24),
                    itemBuilder: (context, index) => _buildDayRow(index),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _isLoading
          ? null
          : Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -5))],
              ),
              child: SafeArea(
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveHours,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: _isSaving 
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
                        : Text('Save Hours', style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildDayRow(int index) {
    final schedule = _schedules[index];
    final isClosed = schedule.isClosed;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(schedule.dayName, style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              Row(
                children: [
                  Text(isClosed ? 'Closed today' : 'Open', style: GoogleFonts.manrope(fontSize: 14, fontWeight: FontWeight.w600, color: isClosed ? Colors.red.shade400 : AppColors.primary)),
                  const SizedBox(width: 8),
                  Switch.adaptive(
                    value: isClosed,
                    onChanged: (v) => setState(() => schedule.isClosed = v),
                    activeColor: Colors.red.shade400,
                    activeTrackColor: Colors.red.shade100,
                    inactiveThumbColor: AppColors.primary,
                    inactiveTrackColor: AppColors.primary.withValues(alpha: 0.3),
                  ),
                ],
              ),
            ],
          ),
          if (!isClosed) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _buildTimePicker(schedule.openTime, true, index)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text('to', style: GoogleFonts.manrope(fontSize: 14, color: Colors.grey.shade500)),
                ),
                Expanded(child: _buildTimePicker(schedule.closeTime, false, index)),
              ],
            ),
          ]
        ],
      ),
    );
  }

  Widget _buildTimePicker(TimeOfDay time, bool isOpenTime, int dayIndex) {
    return InkWell(
      onTap: () => _pickTime(dayIndex, isOpenTime),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.access_time, size: 16, color: Colors.grey.shade600),
            const SizedBox(width: 8),
            Text(time.format(context), style: GoogleFonts.manrope(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
          ],
        ),
      ),
    );
  }
}
