import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/vendor_card_model.dart';
import '../services/discovery_service.dart';
import '../widgets/discovery_remote_image.dart';

class FavouritesScreen extends ConsumerStatefulWidget {
  const FavouritesScreen({super.key});
  @override
  ConsumerState<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends ConsumerState<FavouritesScreen> {
  List<VendorCardModel> _vendors = [];
  bool _isLoading = true;
  final Set<String> _removingVendorIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final service = ref.read(discoveryServiceProvider);
      final vendors = await service.getFavourites();
      if (mounted)
        setState(() {
          _vendors = vendors;
          _isLoading = false;
        });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _confirmRemove(VendorCardModel vendor) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Center(
              child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 20),
          Text('Remove from Saved?',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          Text(
              '${vendor.businessName} will be removed from your saved vendors.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: Colors.grey.shade500, fontSize: 14)),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        side: BorderSide(color: Colors.grey.shade300)),
                    child: Text('Cancel',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary)),
                  )),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _removeFavourite(vendor);
                    },
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade600,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0),
                    child: Text('Remove',
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                  )),
            ),
          ]),
        ]),
      ),
    );
  }

  Future<void> _removeFavourite(VendorCardModel vendor) async {
    final id = vendor.vendorProfileId;
    if (id.isEmpty || _removingVendorIds.contains(id)) return;

    final idx = _vendors.indexWhere((v) => v.vendorProfileId == id);
    if (idx < 0) return;

    _removingVendorIds.add(id);
    setState(() => _vendors.removeAt(idx));
    try {
      await ref
          .read(discoveryServiceProvider)
          .removeFavourite(vendorProfileId: id);
    } catch (_) {
      if (mounted) {
        setState(() {
          final insertAt = idx.clamp(0, _vendors.length);
          _vendors.insert(insertAt, vendor);
        });
      }
    } finally {
      _removingVendorIds.remove(id);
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
        title: Text('Saved',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.primary)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              size: 18, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
      ),
      body: _isLoading
          ? _buildShimmer()
          : (_vendors.isEmpty ? _buildEmpty() : _buildList()),
    );
  }

  // ── Shimmer ───────────────────────────────────────────────────────

  Widget _buildShimmer() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: List.generate(
          3,
          (_) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _shimmerBox(double.infinity, 160, 16),
                      const SizedBox(height: 10),
                      _shimmerBox(180, 18, 6),
                      const SizedBox(height: 6),
                      _shimmerBox(120, 14, 6),
                    ]),
              )),
    );
  }

  Widget _shimmerBox(double w, double h, double r) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.3, end: 1.0),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeInOut,
      builder: (_, v, __) => Opacity(
        opacity: v < 0.65 ? v : 1.3 - v,
        child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(r))),
      ),
      onEnd: () {},
    );
  }

  // ── Empty State ───────────────────────────────────────────────────

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Heart illustration
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Stack(alignment: Alignment.center, children: [
              Icon(Icons.favorite_rounded,
                  size: 52, color: AppColors.primary.withValues(alpha: 0.2)),
              Positioned(
                top: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 8)
                      ]),
                  child: Icon(Icons.favorite_rounded,
                      size: 18, color: AppColors.primary),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 28),
          Text('No saved vendors yet',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          Text(
            'Keep track of your favorite healthy spots and go-to meals. Tap the heart icon on any vendor to save them for quick access later.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(
                color: Colors.grey.shade500, fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: () => context.go('/home'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 0),
              icon: const Icon(Icons.search_rounded,
                  color: Colors.white, size: 20),
              label: Text('Explore vendors',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white)),
            ),
          ),
        ]),
      ),
    );
  }

  // ── Vendor List ───────────────────────────────────────────────────

  Widget _buildList() {
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.primary,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: _vendors.length,
        itemBuilder: (_, i) => _buildCard(_vendors[i]),
      ),
    );
  }

  Widget _buildCard(VendorCardModel vendor) {
    return GestureDetector(
      onTap: () => context.push(
        '/vendor-menu/${vendor.vendorProfileId}',
        extra: {'vendorName': vendor.businessName},
      ),
      onLongPress: () => _confirmRemove(vendor),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4))
            ]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Banner
          Stack(children: [
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(18)),
              child: SizedBox(
                width: double.infinity,
                height: 160,
                child: vendor.bannerUrl != null
                    ? discoveryRemoteOrAssetImage(
                        vendor.bannerUrl,
                        fit: BoxFit.cover,
                        error: (_, __, ___) => _bannerFallback(),
                      )
                    : _bannerFallback(),
              ),
            ),
            // Rating badge
            Positioned(
              bottom: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 4)
                    ]),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.star_rounded,
                      size: 14, color: Colors.amber.shade700),
                  const SizedBox(width: 3),
                  Text(vendor.avgRating.toStringAsFixed(1),
                      style: GoogleFonts.manrope(
                          fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
            // Open/Closed badge
            Positioned(
              bottom: 10,
              left: 60,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    color:
                        vendor.isOpen ? AppColors.primary : Colors.red.shade600,
                    borderRadius: BorderRadius.circular(8)),
                child: Text(vendor.isOpen ? 'OPEN' : 'CLOSED',
                    style: GoogleFonts.manrope(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.5)),
              ),
            ),
            // Heart (filled)
            Positioned(
              top: 10,
              right: 10,
              child: GestureDetector(
                onTap: () => _confirmRemove(vendor),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 6)
                      ]),
                  child: Icon(Icons.favorite_rounded,
                      size: 20, color: Colors.red.shade400),
                ),
              ),
            ),
          ]),
          // Info
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(vendor.businessName,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 4),
              Text(
                '${vendor.cuisine ?? "Multi-Cuisine"} · 15-20 min',
                style: GoogleFonts.manrope(
                    fontSize: 12, color: Colors.grey.shade500),
              ),
              if (vendor.subsidyBadge != null &&
                  vendor.subsidyBadge!.subsidyPerMeal > 0) ...[
                const SizedBox(height: 6),
                Row(children: [
                  Icon(Icons.discount_rounded,
                      size: 14, color: AppColors.primary),
                  const SizedBox(width: 4),
                  Text(
                      '₹${vendor.subsidyBadge!.subsidyPerMeal.toInt()} SUBSIDY',
                      style: GoogleFonts.manrope(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                          letterSpacing: 0.3)),
                ]),
              ],
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _bannerFallback() {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.06),
      child: Center(
          child: Icon(Icons.restaurant_rounded,
              size: 40, color: AppColors.primary.withValues(alpha: 0.2))),
    );
  }
}
