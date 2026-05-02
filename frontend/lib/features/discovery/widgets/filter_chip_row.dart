import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/vendor_list_provider.dart';

class FilterChipRow extends StatelessWidget {
  final VendorFilter activeFilter;
  final void Function(VendorFilter filter) onFilterChanged;

  const FilterChipRow({
    super.key,
    required this.activeFilter,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        children: [
          _buildChip('All', VendorFilter.all, null),
          _buildChip(
              'Open Now', VendorFilter.openNow, Icons.access_time_rounded),
          _buildChip('Veg', VendorFilter.veg, Icons.eco_rounded),
          _buildChip('Non-Veg', VendorFilter.nonVeg, null),
          _buildChip('Top Rated', VendorFilter.topRated, Icons.star_rounded),
        ],
      ),
    );
  }

  Widget _buildChip(String label, VendorFilter filter, IconData? icon) {
    final isActive = activeFilter == filter;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => onFilterChanged(filter),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive ? AppColors.primary : Colors.grey.shade300,
            ),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: isActive ? Colors.white : Colors.grey.shade600,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: GoogleFonts.manrope(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isActive ? Colors.white : Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
