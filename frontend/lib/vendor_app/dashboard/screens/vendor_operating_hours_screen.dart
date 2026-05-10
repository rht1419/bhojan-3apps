import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../menu/providers/vendor_menu_provider.dart';

// ──────────────────────────────────────────────────────────
// Data models
// ──────────────────────────────────────────────────────────

class DaySchedule {
  final int dayOfWeek;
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

class CategorySlot {
  String? id; // null = not yet saved
  /// -1 = every day; 0=Mon … 6=Sun (matches API `days_of_week`)
  List<int> daysOfWeek;
  TimeOfDay startTime;
  TimeOfDay endTime;
  String? label;
  List<Map<String, dynamic>> categories; // [{id, name}]

  CategorySlot({
    this.id,
    required this.daysOfWeek,
    required this.startTime,
    required this.endTime,
    this.label,
    required this.categories,
  });
}

// ──────────────────────────────────────────────────────────
// Screen
// ──────────────────────────────────────────────────────────

class VendorOperatingHoursScreen extends ConsumerStatefulWidget {
  const VendorOperatingHoursScreen({super.key});

  @override
  ConsumerState<VendorOperatingHoursScreen> createState() =>
      _VendorOperatingHoursScreenState();
}

class _VendorOperatingHoursScreenState
    extends ConsumerState<VendorOperatingHoursScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  bool _isSaving = false;
  late TabController _tabController;

  final List<DaySchedule> _schedules = [
    DaySchedule(dayOfWeek: 0, dayName: 'Monday'),
    DaySchedule(dayOfWeek: 1, dayName: 'Tuesday'),
    DaySchedule(dayOfWeek: 2, dayName: 'Wednesday'),
    DaySchedule(dayOfWeek: 3, dayName: 'Thursday'),
    DaySchedule(dayOfWeek: 4, dayName: 'Friday'),
    DaySchedule(dayOfWeek: 5, dayName: 'Saturday'),
    DaySchedule(dayOfWeek: 6, dayName: 'Sunday', isClosed: true),
  ];

  List<CategorySlot> _slots = [];
  List<Map<String, dynamic>> _allCategories = [];
  bool _canEditSlots = true;

  // Closures tab state
  bool _isAcceptingOrders = true;
  DateTime? _pauseUntil;
  bool _closuresLoading = true;
  List<Map<String, dynamic>> _holidays = [];
  bool _holidaysLoading = true;

  static const _dayNamesShort = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];

  static String _dayChipLabel(int d) {
    if (d == -1) return 'Every Day';
    if (d >= 0 && d <= 6) return _dayNamesShort[d];
    return '?';
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  static TimeOfDay _parseHm(String? s) {
    if (s == null || s.length < 4) return const TimeOfDay(hour: 9, minute: 0);
    final parts = s.split(':');
    if (parts.length < 2) return const TimeOfDay(hour: 9, minute: 0);
    return TimeOfDay(
      hour: (int.tryParse(parts[0]) ?? 9).clamp(0, 23),
      minute: (int.tryParse(parts[1]) ?? 0).clamp(0, 59),
    );
  }

  static String _fmtHm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    if (AppConfig.useMockServices) {
      await Future.delayed(const Duration(milliseconds: 300));
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    final svc = ref.read(vendorMenuApiProvider);
    try {
      final results = await Future.wait([
        svc.getHours(),
        svc.getSlots(),
        svc.getCategories(),
      ]);

      final hours = results[0] as List<Map<String, dynamic>>;
      final slotsResponse = results[1] as Map<String, dynamic>;
      final cats = results[2] as List<Map<String, dynamic>>;
      final canEditSlots = slotsResponse['can_edit_slots'] as bool? ?? true;
      final rawSlots = slotsResponse['slots'] as List? ?? [];

      // Load capacity settings and holidays in parallel
      final closureResults = await Future.wait([
        svc.getCapacitySettings(),
        svc.getHolidays(),
      ]);
      final capacityData = closureResults[0] as Map<String, dynamic>;
      final holidays = closureResults[1] as List<Map<String, dynamic>>;
      final pauseUntilStr = capacityData['pause_until'] as String?;

      for (final row in hours) {
        final dow = (row['day_of_week'] as num?)?.toInt();
        if (dow == null || dow < 0 || dow > 6) continue;
        final s = _schedules[dow];
        s.isClosed = row['is_closed'] as bool? ?? false;
        s.openTime = _parseHm(row['open_time_ist']?.toString());
        s.closeTime = _parseHm(row['close_time_ist']?.toString());
      }

      if (mounted) {
        setState(() {
          _isAcceptingOrders = capacityData['is_accepting_orders'] as bool? ?? true;
          _pauseUntil = pauseUntilStr != null ? DateTime.tryParse(pauseUntilStr) : null;
          _holidays = holidays;
          _closuresLoading = false;
          _holidaysLoading = false;
          _allCategories = cats;
          _canEditSlots = canEditSlots;
          _slots = rawSlots.map((s) {
            final rawCats = s['categories'] as List? ?? [];
            return CategorySlot(
              id: s['id'] as String?,
              daysOfWeek: (s['days_of_week'] as List?)
                      ?.map((d) => (d as num).toInt())
                      .toList() ??
                  [0],
              startTime: _parseHm(s['start_time_ist']?.toString()),
              endTime: _parseHm(s['end_time_ist']?.toString()),
              label: s['label'] as String?,
              categories: rawCats
                  .map((c) => Map<String, dynamic>.from(c as Map))
                  .toList(),
            );
          }).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not load hours: $e',
              style: GoogleFonts.manrope()),
          backgroundColor: Colors.red.shade700,
        ));
      }
    }
  }

  // ── Save operating hours ──────────────────────────────

  Future<void> _saveHours() async {
    setState(() => _isSaving = true);
    final payload = _schedules.map((s) => <String, dynamic>{
          'day_of_week': s.dayOfWeek,
          'is_closed': s.isClosed,
          if (!s.isClosed) ...{
            'open_time_ist': _fmtHm(s.openTime),
            'close_time_ist': _fmtHm(s.closeTime),
          },
        }).toList();

    if (AppConfig.useMockServices) {
      await Future.delayed(const Duration(milliseconds: 400));
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Hours saved (mock).'),
            backgroundColor: AppColors.primary));
      }
      return;
    }
    try {
      await ref.read(vendorMenuApiProvider).saveHours(payload);
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Hours saved.'), backgroundColor: AppColors.primary));
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text('Could not save hours: $e', style: GoogleFonts.manrope()),
        backgroundColor: Colors.red.shade700,
      ));
    }
  }

  // ── Slot CRUD ─────────────────────────────────────────

  Future<void> _deleteSlot(CategorySlot slot) async {
    if (slot.id == null) {
      setState(() => _slots.remove(slot));
      return;
    }
    try {
      await ref.read(vendorMenuApiProvider).deleteSlot(slot.id!);
      setState(() => _slots.remove(slot));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Slot deleted.'),
            backgroundColor: AppColors.primary));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Could not delete slot: $e'),
          backgroundColor: Colors.red.shade700,
        ));
      }
    }
  }

  Future<void> _showSlotSheet({CategorySlot? existing}) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SlotSheet(
        existing: existing,
        allCategories: _allCategories,
        onSave: (slot) async {
          final svc = ref.read(vendorMenuApiProvider);
          final body = {
            'days_of_week': slot.daysOfWeek,
            'start_time_ist': _fmtHm(slot.startTime),
            'end_time_ist': _fmtHm(slot.endTime),
            if (slot.label != null && slot.label!.isNotEmpty) 'label': slot.label,
            'category_ids':
                slot.categories.map((c) => c['id'] as String).toList(),
          };
          if (existing?.id != null) {
            await svc.updateSlot(existing!.id!, body);
            await _loadAll();
          } else {
            final created = await svc.createSlot(body);
            setState(() {
              _slots.add(CategorySlot(
                id: created['id'] as String?,
                daysOfWeek: (created['days_of_week'] as List?)
                        ?.map((d) => (d as num).toInt())
                        .toList() ??
                    slot.daysOfWeek,
                startTime: slot.startTime,
                endTime: slot.endTime,
                label: slot.label,
                categories: slot.categories,
              ));
            });
          }
        },
      ),
    );
  }

  // ── Time picker helper ────────────────────────────────

  Future<void> _pickTime(int dayIndex, bool isOpen) async {
    if (_schedules[dayIndex].isClosed) return;
    final init =
        isOpen ? _schedules[dayIndex].openTime : _schedules[dayIndex].closeTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: init,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isOpen) {
          _schedules[dayIndex].openTime = picked;
        } else {
          _schedules[dayIndex].closeTime = picked;
        }
      });
    }
  }

  // ── Build ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text('Operating Hours',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: Colors.grey.shade500,
          indicatorColor: AppColors.primary,
          labelStyle: GoogleFonts.manrope(fontWeight: FontWeight.w700),
          tabs: const [
            Tab(text: 'Weekly Hours'),
            Tab(text: 'Category Slots'),
            Tab(text: 'Closures'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildHoursTab(),
                _buildSlotsTab(),
                _buildClosuresTab(),
              ],
            ),
      bottomNavigationBar: _isLoading
          ? null
          : Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -5))
                ],
              ),
              child: SafeArea(
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveHours,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : Text('Save Hours',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white)),
                  ),
                ),
              ),
            ),
    );
  }

  // ── Weekly Hours Tab ──────────────────────────────────

  Widget _buildHoursTab() {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 24),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'Set your weekly opening and closing times.',
            style: AppTextStyles.bodyMedium
                .copyWith(color: Colors.grey.shade600),
          ),
        ),
        const SizedBox(height: 24),
        Container(
          color: Colors.white,
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _schedules.length,
            separatorBuilder: (_, __) => Divider(
                height: 1,
                color: Colors.grey.shade100,
                indent: 24,
                endIndent: 24),
            itemBuilder: (_, i) => _buildDayRow(i),
          ),
        ),
      ],
    );
  }

  Widget _buildDayRow(int index) {
    final s = _schedules[index];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(s.dayName,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
              Row(children: [
                Text(
                    s.isClosed ? 'Closed' : 'Open',
                    style: GoogleFonts.manrope(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: s.isClosed
                            ? Colors.red.shade400
                            : AppColors.primary)),
                const SizedBox(width: 8),
                Switch.adaptive(
                  value: s.isClosed,
                  onChanged: (v) => setState(() => s.isClosed = v),
                  activeColor: Colors.red.shade400,
                  activeTrackColor: Colors.red.shade100,
                  inactiveThumbColor: AppColors.primary,
                  inactiveTrackColor:
                      AppColors.primary.withValues(alpha: 0.3),
                ),
              ]),
            ],
          ),
          if (!s.isClosed) ...[
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _buildTimePicker(s.openTime, true, index)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('to',
                    style: GoogleFonts.manrope(
                        fontSize: 14, color: Colors.grey.shade500)),
              ),
              Expanded(child: _buildTimePicker(s.closeTime, false, index)),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _buildTimePicker(TimeOfDay time, bool isOpen, int dayIndex) {
    return InkWell(
      onTap: () => _pickTime(dayIndex, isOpen),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding:
            const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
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
            Text(time.format(context),
                style: GoogleFonts.manrope(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
          ],
        ),
      ),
    );
  }

  // ── Category Slots Tab ────────────────────────────────

  Widget _buildSlotsTab() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Define time slots and choose which menu categories are available during each slot. e.g. Breakfast (7–10 AM): Breakfast + Beverages.',
          style: AppTextStyles.bodyMedium
              .copyWith(color: Colors.grey.shade600),
        ),
        const SizedBox(height: 20),
        if (_slots.isEmpty)
          _buildEmptySlots()
        else ...[
          ..._slots.map((slot) => _buildSlotCard(slot)),
          const SizedBox(height: 8),
        ],
        if (!_canEditSlots)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lock_outline, color: Colors.orange.shade700, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Slot management is currently controlled by admin. Contact your admin to make changes.',
                    style: GoogleFonts.manrope(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.orange.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_canEditSlots)
          OutlinedButton.icon(
            onPressed: () => _showSlotSheet(),
            icon: const Icon(Icons.add, color: AppColors.primary),
            label: Text('Add Category Slot',
                style: GoogleFonts.manrope(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 14),
              minimumSize: const Size(double.infinity, 0),
            ),
          ),
      ],
    );
  }

  Widget _buildClosuresTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Temporary Closure ──────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.pause_circle_outline, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Text('Temporary Closure', style: AppTextStyles.headlineSmall.copyWith(fontSize: 16)),
                ]),
                const SizedBox(height: 6),
                Text(
                  'Pause new orders without changing your regular schedule.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
                const SizedBox(height: 16),
                if (_closuresLoading)
                  const Center(child: CircularProgressIndicator(strokeWidth: 2))
                else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Accept new orders', style: AppTextStyles.labelLarge),
                        const SizedBox(height: 4),
                        Text(
                          _isAcceptingOrders ? 'Orders are live' : 'Orders are paused',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _isAcceptingOrders ? Colors.green : AppColors.error,
                          ),
                        ),
                      ]),
                      Switch.adaptive(
                        value: _isAcceptingOrders,
                        activeColor: Colors.green,
                        onChanged: (val) async {
                          setState(() => _isAcceptingOrders = val);
                          try {
                            await ref.read(vendorMenuApiProvider).updateCapacitySettings(accepting: val);
                            if (!val && mounted) {
                              // Offer to set a reopen time
                              final picked = await showDateTimePicker(context);
                              if (picked != null && mounted) {
                                await ref.read(vendorMenuApiProvider).updateCapacitySettings(
                                  pauseUntil: picked.toUtc().toIso8601String(),
                                );
                                setState(() => _pauseUntil = picked);
                              }
                            }
                            if (val && mounted) {
                              await ref.read(vendorMenuApiProvider).updateCapacitySettings(clearPauseUntil: true);
                              setState(() => _pauseUntil = null);
                            }
                          } catch (_) {
                            if (!mounted) return;
                            setState(() => _isAcceptingOrders = !val);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Could not update status. Please try again.'), backgroundColor: Colors.red),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                  if (_pauseUntil != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.schedule, color: Colors.orange.shade700, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Paused until ${_fmtDateTime(_pauseUntil!)}',
                              style: TextStyle(color: Colors.orange.shade800, fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              try {
                                await ref.read(vendorMenuApiProvider).updateCapacitySettings(clearPauseUntil: true);
                                setState(() => _pauseUntil = null);
                              } catch (_) {
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Could not clear pause.'), backgroundColor: Colors.red),
                                );
                              }
                            },
                            child: const Text('Clear', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Holiday / Exception Dates ───────────────────────────────────
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [
                      const Icon(Icons.event_busy_outlined, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Text('Holiday Closures', style: AppTextStyles.headlineSmall.copyWith(fontSize: 16)),
                    ]),
                    TextButton.icon(
                      onPressed: _showAddHolidaySheet,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add'),
                      style: TextButton.styleFrom(foregroundColor: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Vendor will appear as closed on these dates.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
                const SizedBox(height: 14),
                if (_holidaysLoading)
                  const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2)))
                else if (_holidays.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Text('No holidays set.', style: TextStyle(color: Colors.grey.shade500)),
                  )
                else
                  ..._holidays.map((h) => _buildHolidayRow(h)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHolidayRow(Map<String, dynamic> holiday) {
    final id = holiday['id'] as String? ?? '';
    final rawDate = holiday['date'] as String? ?? '';
    final reason = holiday['reason'] as String?;
    DateTime? parsedDate;
    try { parsedDate = DateTime.parse(rawDate); } catch (_) {}
    final label = parsedDate != null
        ? '${parsedDate.day.toString().padLeft(2, '0')}/${parsedDate.month.toString().padLeft(2, '0')}/${parsedDate.year}'
        : rawDate;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.event, color: AppColors.primary, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            if (reason != null && reason.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(reason, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              ),
          ])),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
            onPressed: () async {
              try {
                await ref.read(vendorMenuApiProvider).deleteHoliday(id);
                setState(() => _holidays.removeWhere((h) => h['id'] == id));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Holiday removed.'), backgroundColor: AppColors.primary),
                );
              } catch (_) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Could not remove holiday.'), backgroundColor: AppColors.error),
                );
              }
            },
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddHolidaySheet() async {
    DateTime? selectedDate;
    final reasonCtrl = TextEditingController();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        bool sheetLoading = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
            padding: EdgeInsets.only(
              left: 24, right: 24, top: 24,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Add Holiday', style: AppTextStyles.headlineSmall),
                const SizedBox(height: 16),
                // Date picker button
                GestureDetector(
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: now,
                      firstDate: now,
                      lastDate: now.add(const Duration(days: 365)),
                      builder: (ctx, child) => Theme(
                        data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.light(primary: AppColors.primary)),
                        child: child!,
                      ),
                    );
                    if (picked != null) setSheetState(() => selectedDate = picked);
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(10),
                      color: Colors.grey.shade50,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Text(
                          selectedDate != null
                              ? '${selectedDate!.day.toString().padLeft(2, '0')}/${selectedDate!.month.toString().padLeft(2, '0')}/${selectedDate!.year}'
                              : 'Select date',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: selectedDate != null ? AppColors.textPrimary : Colors.grey.shade400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Reason (optional)', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                TextField(
                  controller: reasonCtrl,
                  decoration: InputDecoration(
                    hintText: 'e.g. National Holiday, Staff leave...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary)),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: (sheetLoading || selectedDate == null) ? null : () async {
                      setSheetState(() => sheetLoading = true);
                      try {
                        final isoDate = selectedDate!.toIso8601String().substring(0, 10);
                        final holiday = await ref.read(vendorMenuApiProvider).createHoliday(
                          isoDate,
                          reason: reasonCtrl.text.trim().isEmpty ? null : reasonCtrl.text.trim(),
                        );
                        if (!mounted) return;
                        Navigator.of(ctx).pop();
                        setState(() => _holidays = [..._holidays, holiday]..sort((a, b) {
                          final da = a['date'] as String? ?? '';
                          final db = b['date'] as String? ?? '';
                          return da.compareTo(db);
                        }));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Holiday added.'), backgroundColor: AppColors.primary),
                        );
                      } catch (e) {
                        setSheetState(() => sheetLoading = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.red),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      disabledBackgroundColor: Colors.grey.shade300,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: sheetLoading
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('Add Holiday', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    reasonCtrl.dispose();
  }

  /// Shows a date+time picker and returns the selected DateTime (in local time).
  Future<DateTime?> showDateTimePicker(BuildContext context) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.light(primary: AppColors.primary)),
        child: child!,
      ),
    );
    if (date == null || !context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.light(primary: AppColors.primary)),
        child: child!,
      ),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  String _fmtDateTime(DateTime dt) {
    final d = '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final suffix = dt.hour < 12 ? 'AM' : 'PM';
    final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    return '$d at $h12:$m $suffix';
  }

  Widget _buildEmptySlots() {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(children: [
        Icon(Icons.schedule_outlined, size: 48, color: Colors.grey.shade300),
        const SizedBox(height: 12),
        Text('No category slots yet',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500)),
        const SizedBox(height: 6),
        Text('Add slots to control which categories appear at different times of day.',
            textAlign: TextAlign.center,
            style: GoogleFonts.manrope(
                fontSize: 13, color: Colors.grey.shade400)),
      ]),
    );
  }

  Widget _buildSlotCard(CategorySlot slot) {
    final sortedDays = [...slot.daysOfWeek]..sort();
    final dayChips = sortedDays.contains(-1)
        ? <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Every Day',
                style: GoogleFonts.manrope(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary),
              ),
            ),
          ]
        : sortedDays
            .where((d) => d >= 0 && d <= 6)
            .map(
              (d) => Padding(
                padding: const EdgeInsets.only(right: 6, bottom: 4),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _dayChipLabel(d),
                    style: GoogleFonts.manrope(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary),
                  ),
                ),
              ),
            )
            .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: dayChips,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${slot.startTime.format(context)}  →  ${slot.endTime.format(context)}',
                    style: GoogleFonts.manrope(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary),
                  ),
                ),
                if (_canEditSlots)
                  IconButton(
                    icon: const Icon(Icons.edit_outlined,
                        size: 20, color: AppColors.primary),
                    onPressed: () => _showSlotSheet(existing: slot),
                    visualDensity: VisualDensity.compact,
                  ),
                if (_canEditSlots)
                  IconButton(
                    icon: Icon(Icons.delete_outline,
                        size: 20, color: Colors.red.shade400),
                    onPressed: () => _deleteSlot(slot),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (slot.label != null && slot.label!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(slot.label!,
                  style: GoogleFonts.manrope(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600)),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: slot.categories.map((cat) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(cat['name'] as String? ?? '',
                      style: GoogleFonts.manrope(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary)),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────
// Slot add/edit bottom sheet
// ──────────────────────────────────────────────────────────

class _SlotSheet extends StatefulWidget {
  final CategorySlot? existing;
  final List<Map<String, dynamic>> allCategories;
  final Future<void> Function(CategorySlot) onSave;

  const _SlotSheet({
    required this.existing,
    required this.allCategories,
    required this.onSave,
  });

  @override
  State<_SlotSheet> createState() => _SlotSheetState();
}

class _SlotSheetState extends State<_SlotSheet> {
  late Set<int> _selectedDays;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late TextEditingController _labelCtrl;
  late Set<String> _selectedCatIds;
  bool _saving = false;

  /// Order: Every Day first, then Mon–Sun (matches API 0–6).
  static const _sheetDayChoices = <(int, String)>[
    (-1, 'Every Day'),
    (0, 'Mon'),
    (1, 'Tue'),
    (2, 'Wed'),
    (3, 'Thu'),
    (4, 'Fri'),
    (5, 'Sat'),
    (6, 'Sun'),
  ];

  bool _isDayChipSelected(int day) {
    if (day == -1) {
      return _selectedDays.length == 1 && _selectedDays.contains(-1);
    }
    return _selectedDays.contains(day) && !_selectedDays.contains(-1);
  }

  void _toggleDay(int day) {
    setState(() {
      if (day == -1) {
        _selectedDays = {-1};
      } else {
        _selectedDays.remove(-1);
        if (_selectedDays.contains(day)) {
          _selectedDays.remove(day);
        } else {
          _selectedDays.add(day);
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null && e.daysOfWeek.isNotEmpty) {
      _selectedDays = Set<int>.from(e.daysOfWeek);
    } else {
      _selectedDays = {-1};
    }
    _startTime = e?.startTime ?? const TimeOfDay(hour: 7, minute: 0);
    _endTime = e?.endTime ?? const TimeOfDay(hour: 10, minute: 0);
    _labelCtrl = TextEditingController(text: e?.label ?? '');
    _selectedCatIds =
        Set<String>.from(e?.categories.map((c) => c['id'] as String) ?? []);
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime(bool isStart) async {
    final init = isStart ? _startTime : _endTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: init,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
      });
    }
  }

  Future<void> _save() async {
    if (_selectedDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Select at least one day.'),
          backgroundColor: Colors.red));
      return;
    }
    if (_selectedCatIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Select at least one category.'),
          backgroundColor: Colors.red));
      return;
    }
    setState(() => _saving = true);
    final selectedCats = widget.allCategories
        .where((c) => _selectedCatIds.contains(c['id'] as String))
        .toList();
    final daysOfWeek = List<int>.from(_selectedDays)..sort();
    try {
      await widget.onSave(CategorySlot(
        id: widget.existing?.id,
        daysOfWeek: daysOfWeek,
        startTime: _startTime,
        endTime: _endTime,
        label: _labelCtrl.text.trim().isEmpty ? null : _labelCtrl.text.trim(),
        categories: selectedCats,
      ));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red.shade700,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              widget.existing == null ? 'Add Category Slot' : 'Edit Slot',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary),
            ),
            const SizedBox(height: 20),

            // Label
            Text('Label (optional)',
                style: GoogleFonts.manrope(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600)),
            const SizedBox(height: 8),
            TextField(
              controller: _labelCtrl,
              decoration: InputDecoration(
                hintText: 'e.g. Breakfast, Lunch, Snacks',
                hintStyle: GoogleFonts.manrope(color: Colors.grey.shade400),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade200)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade200)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: AppColors.primary)),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 14),
              ),
              style: GoogleFonts.manrope(),
            ),

            const SizedBox(height: 20),

            Text('Days',
                style: GoogleFonts.manrope(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _sheetDayChoices.map((choice) {
                final value = choice.$1;
                final label = choice.$2;
                final selected = _isDayChipSelected(value);
                return GestureDetector(
                  onTap: () => _toggleDay(value),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color:
                          selected ? AppColors.primary : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: selected
                              ? AppColors.primary
                              : Colors.grey.shade200),
                    ),
                    child: Text(
                      label,
                      style: GoogleFonts.manrope(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: selected
                              ? Colors.white
                              : AppColors.textPrimary),
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 20),

            // Time range
            Text('Time Range',
                style: GoogleFonts.manrope(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _timeBtn(_startTime, true)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('to',
                    style: GoogleFonts.manrope(
                        fontSize: 14, color: Colors.grey.shade500)),
              ),
              Expanded(child: _timeBtn(_endTime, false)),
            ]),

            const SizedBox(height: 20),

            // Categories
            Text('Categories available in this slot',
                style: GoogleFonts.manrope(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600)),
            const SizedBox(height: 8),
            if (widget.allCategories.isEmpty)
              Text('No categories found. Create categories first.',
                  style: GoogleFonts.manrope(
                      fontSize: 13, color: Colors.grey.shade400))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: widget.allCategories.map((cat) {
                  final id = cat['id'] as String;
                  final selected = _selectedCatIds.contains(id);
                  return GestureDetector(
                    onTap: () => setState(() {
                      if (selected) {
                        _selectedCatIds.remove(id);
                      } else {
                        _selectedCatIds.add(id);
                      }
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primary
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: selected
                                ? AppColors.primary
                                : Colors.grey.shade200),
                      ),
                      child: Text(cat['name'] as String? ?? '',
                          style: GoogleFonts.manrope(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? Colors.white
                                  : AppColors.textPrimary)),
                    ),
                  );
                }).toList(),
              ),

            const SizedBox(height: 28),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : Text('Save Slot',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timeBtn(TimeOfDay time, bool isStart) {
    return InkWell(
      onTap: () => _pickTime(isStart),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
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
            Text(time.format(context),
                style: GoogleFonts.manrope(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
          ],
        ),
      ),
    );
  }
}
