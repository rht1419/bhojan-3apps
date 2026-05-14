import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/vendor_card_model.dart';
import 'discovery_remote_image.dart';

class VendorCard extends StatelessWidget {
  final VendorCardModel vendor;
  final bool showSubsidy;
  final VoidCallback? onTap;
  final VoidCallback? onFavouriteTap;

  const VendorCard({
    super.key,
    required this.vendor,
    this.showSubsidy = true,
    this.onTap,
    this.onFavouriteTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.shade100),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Banner Image ──────────────────────────
                _buildBanner(),
                // ── Details ───────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Name + Rating
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              vendor.businessName,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildRating(),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Cuisine
                      if (vendor.cuisine != null)
                        Text(
                          vendor.cuisine!,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: Colors.grey.shade500,
                            fontSize: 13,
                          ),
                        ),
                      const SizedBox(height: 10),
                      // Bottom row: tags + wait time + view menu
                      Row(
                        children: [
                          // Food type badges — reflect the vendor's actual menu
                          if (vendor.isFeatured) ...[
                            _buildBadge('PREMIUM', AppColors.primary,
                                Icons.star_rounded),
                            const SizedBox(width: 8),
                          ] else ...[
                            ..._buildFoodTypeBadges(vendor.foodTypes),
                          ],
                          // Wait time
                          if (vendor.estimatedWaitMins != null) ...[
                            Icon(Icons.schedule_rounded,
                                size: 14, color: Colors.grey.shade500),
                            const SizedBox(width: 3),
                            Text(
                              '${vendor.estimatedWaitMins} MIN',
                              style: AppTextStyles.labelMedium.copyWith(
                                color: Colors.grey.shade500,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const Spacer(),
                          // View Menu link
                          Text(
                            'View Menu',
                            style: AppTextStyles.labelMedium.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Banner ────────────────────────────────────────────────────────

  Widget _buildBanner() {
    return Stack(
      children: [
        // Image
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          child: SizedBox(
            height: 160,
            width: double.infinity,
            child: vendor.bannerUrl != null
                ? discoveryRemoteOrAssetImage(
                    vendor.bannerUrl,
                    fit: BoxFit.cover,
                    error: (_, __, ___) => _fallbackBanner(),
                  )
                : _fallbackBanner(),
          ),
        ),
        // Open/Closed badge
        Positioned(
          top: 12,
          left: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: vendor.isOpen
                  ? AppColors.primary.withValues(alpha: 0.9)
                  : Colors.red.shade600.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              vendor.isOpen ? 'OPEN' : 'CLOSED',
              style: GoogleFonts.manrope(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
        // Subsidy badge
        if (showSubsidy &&
            vendor.subsidyBadge != null &&
            vendor.subsidyBadge!.applicable)
          Positioned(
            bottom: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                vendor.subsidyBadge!.label,
                style: GoogleFonts.manrope(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        // Favourite: outline heart when off, filled red heart when saved (EP-59)
        Positioned(
          top: 12,
          right: 12,
          child: GestureDetector(
            onTap: onFavouriteTap,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Icon(
                vendor.isFavourited
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: vendor.isFavourited ? 20 : 18,
                color: vendor.isFavourited
                    ? const Color(0xFFE53935)
                    : Colors.grey.shade600,
                semanticLabel: vendor.isFavourited
                    ? 'In favourites, tap to remove'
                    : 'Add to favourites',
              ),
            ),
          ),
        ),
        // Featured star
        if (vendor.isFeatured)
          Positioned(
            top: 12,
            right: 48,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.amber.shade600,
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(Icons.star_rounded, size: 14, color: Colors.white),
            ),
          ),
      ],
    );
  }

  Widget _fallbackBanner() {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.08),
      child: Center(
        child: Icon(
          Icons.restaurant_rounded,
          size: 48,
          color: AppColors.primary.withValues(alpha: 0.3),
        ),
      ),
    );
  }

  // ── Rating ────────────────────────────────────────────────────────

  Widget _buildRating() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: 14, color: Colors.amber.shade700),
          const SizedBox(width: 3),
          Text(
            vendor.avgRating.toStringAsFixed(1),
            style: GoogleFonts.manrope(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  // ── Food-type badges ──────────────────────────────────────────────
  // Renders one badge per kind of food the vendor offers (VEG / NON-VEG /
  // VEGAN / JAIN). Falls back to "VEG" when no info is available so cards
  // never look empty.
  List<Widget> _buildFoodTypeBadges(List<String> foodTypes) {
    const veg = Color(0xFF388E3C);
    const nonVeg = Color(0xFFC62828);
    const vegan = Color(0xFF2E7D32);
    const jain = Color(0xFFEF6C00);

    final types = foodTypes.map((t) => t.toUpperCase()).toSet();
    final hasVeg = types.contains('VEG');
    final hasNonVeg = types.contains('NON_VEG');
    final hasVegan = types.contains('VEGAN');
    final hasJain = types.contains('JAIN');

    final badges = <Widget>[];
    if (hasVeg) {
      badges.add(_buildBadge('VEG', veg, Icons.circle, iconSize: 8));
    }
    if (hasNonVeg) {
      if (badges.isNotEmpty) badges.add(const SizedBox(width: 6));
      badges.add(_buildBadge('NON-VEG', nonVeg, Icons.circle, iconSize: 8));
    }
    if (hasVegan && !hasVeg) {
      if (badges.isNotEmpty) badges.add(const SizedBox(width: 6));
      badges.add(_buildBadge('VEGAN', vegan, Icons.eco_rounded, iconSize: 10));
    }
    if (hasJain && !hasVeg) {
      if (badges.isNotEmpty) badges.add(const SizedBox(width: 6));
      badges.add(_buildBadge('JAIN', jain, Icons.spa_rounded, iconSize: 10));
    }

    if (badges.isEmpty) {
      badges.add(_buildBadge('VEG', veg, Icons.circle, iconSize: 8));
    }
    badges.add(const SizedBox(width: 8));
    return badges;
  }

  // ── Badge ─────────────────────────────────────────────────────────

  Widget _buildBadge(String text, Color color, IconData icon,
      {double iconSize = 12}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: iconSize, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: GoogleFonts.manrope(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
