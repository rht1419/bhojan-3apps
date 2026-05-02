import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../models/filter_state.dart';

/// Shows the U-22 Filter Bottom Sheet and returns the applied [FilterState],
/// or null if the user dismisses without applying.
Future<FilterState?> showFilterBottomSheet(
  BuildContext context, {
  FilterState initial = FilterState.empty,
}) {
  return showModalBottomSheet<FilterState>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _FilterSheet(initial: initial),
  );
}

class _FilterSheet extends StatefulWidget {
  final FilterState initial;
  const _FilterSheet({required this.initial});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _foodType;
  late bool _isOpenOnly;
  late String? _sortBy;

  @override
  void initState() {
    super.initState();
    _foodType = widget.initial.foodType;
    _isOpenOnly = widget.initial.isOpenOnly;
    _sortBy = widget.initial.sortBy;
  }

  void _reset() => setState(() {
        _foodType = null;
        _isOpenOnly = false;
        _sortBy = null;
      });

  void _apply() {
    Navigator.pop(
        context,
        FilterState(
            foodType: _foodType, isOpenOnly: _isOpenOnly, sortBy: _sortBy));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // Handle
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2)),
          ),
        ),
        const SizedBox(height: 16),

        // Title + Reset
        Row(children: [
          Text('Filters',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          const Spacer(),
          GestureDetector(
            onTap: _reset,
            child: Text('Reset',
                style: GoogleFonts.manrope(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary)),
          ),
        ]),
        const SizedBox(height: 24),

        // ── Food Type ─────────────────────────────────
        _sectionTitle('Food Type'),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _foodChip('All', null),
          _foodChip('Veg', 'VEG'),
          _foodChip('Non-Veg', 'NON_VEG'),
          _foodChip('Vegan', 'VEGAN'),
          _foodChip('Jain', 'JAIN'),
        ]),
        const SizedBox(height: 24),

        // ── Open Now ──────────────────────────────────
        Row(children: [
          _sectionTitle('Open Now'),
          const Spacer(),
          Switch.adaptive(
            value: _isOpenOnly,
            onChanged: (v) => setState(() => _isOpenOnly = v),
            activeColor: AppColors.primary,
          ),
        ]),
        const SizedBox(height: 16),

        // ── Sort By ───────────────────────────────────
        _sectionTitle('Sort By'),
        const SizedBox(height: 10),
        _sortRadio('Price (Low to High)', 'price_asc'),
        _sortRadio('Rating (High to Low)', 'rating'),
        _sortRadio('Low Calorie / More Protein', 'healthy'),
        const SizedBox(height: 24),

        // ── Apply ─────────────────────────────────────
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _apply,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
            child: Text('Apply Filters',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white)),
          ),
        ),
      ]),
    );
  }

  Widget _sectionTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(title,
          style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary)),
    );
  }

  Widget _foodChip(String label, String? type) {
    final isActive = _foodType == type;
    return GestureDetector(
      onTap: () => setState(() => _foodType = type),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isActive ? AppColors.primary : Colors.grey.shade300),
          boxShadow: isActive
              ? [
                  BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 2))
                ]
              : null,
        ),
        child: Text(label,
            style: GoogleFonts.manrope(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isActive ? Colors.white : Colors.grey.shade700)),
      ),
    );
  }

  Widget _sortRadio(String label, String? value) {
    final isSelected = _sortBy == value;
    return GestureDetector(
      onTap: () => setState(() => _sortBy = value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                  color: isSelected ? AppColors.primary : Colors.grey.shade400,
                  width: 2),
            ),
            child: isSelected
                ? Center(
                    child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle, color: AppColors.primary)))
                : null,
          ),
          const SizedBox(width: 12),
          Text(label,
              style: GoogleFonts.manrope(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? AppColors.textPrimary
                      : Colors.grey.shade600)),
        ]),
      ),
    );
  }
}
