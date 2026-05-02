import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/vendor_menu_model.dart';
import '../providers/location_provider.dart';
import '../utils/discovery_context.dart';
import '../services/discovery_service.dart';
import '../widgets/item_detail_sheet.dart';
import '../widgets/discovery_remote_image.dart';

class VendorMenuScreen extends ConsumerStatefulWidget {
  final String vendorId;
  const VendorMenuScreen({super.key, required this.vendorId});

  @override
  ConsumerState<VendorMenuScreen> createState() => _VendorMenuScreenState();
}

class _VendorMenuScreenState extends ConsumerState<VendorMenuScreen> {
  VendorMenuModel? _menu;
  bool _isLoading = true;
  bool _isFavourited = false;
  int _activeCategoryIndex = 0;
  final ScrollController _scrollController = ScrollController();
  final List<GlobalKey> _categoryKeys = [];

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  bool get _isEmployee => ref.read(authNotifierProvider).user?.role == 'USER';

  Future<void> _loadMenu() async {
    setState(() => _isLoading = true);
    try {
      final service = ref.read(discoveryServiceProvider);
      final user = ref.read(authNotifierProvider).user;
      final loc = ref.read(locationNotifierProvider).savedLocation;
      final tenantId = discoveryTenantId(user, loc);
      final menu = await service.getVendorMenu(
        vendorProfileId: widget.vendorId,
        tenantId: tenantId,
      );
      if (mounted) {
        setState(() {
          _menu = menu;
          _isLoading = false;
          _categoryKeys.clear();
          for (var _ in menu.categories) {
            _categoryKeys.add(GlobalKey());
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _scrollToCategory(int index) {
    setState(() => _activeCategoryIndex = index);
    final keyContext = _categoryKeys[index].currentContext;
    if (keyContext != null) {
      Scrollable.ensureVisible(keyContext,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
          alignmentPolicy: ScrollPositionAlignmentPolicy.explicit);
    }
  }

  Color _foodTypeColor(String type) {
    switch (type) {
      case 'VEG':
        return const Color(0xFF388E3C);
      case 'NON_VEG':
        return Colors.red.shade700;
      case 'VEGAN':
        return Colors.purple.shade600;
      case 'JAIN':
        return Colors.orange.shade700;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      body: _isLoading ? _buildSkeleton() : _buildContent(),
    );
  }

  Widget _buildSkeleton() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          _shimmer(double.infinity, 180, 18),
          const SizedBox(height: 16),
          _shimmer(200, 24, 8),
          const SizedBox(height: 8),
          _shimmer(160, 16, 8),
          const SizedBox(height: 24),
          ...List.generate(
              3,
              (_) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            _shimmer(180, 18, 6),
                            const SizedBox(height: 6),
                            _shimmer(120, 14, 6),
                          ])),
                      _shimmer(80, 80, 12),
                    ]),
                  )),
        ]),
      ),
    );
  }

  Widget _shimmer(double w, double h, double r) {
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

  Widget _buildContent() {
    final menu = _menu!;
    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        // App Bar
        SliverAppBar(
          expandedHeight: 220,
          pinned: true,
          backgroundColor: Colors.white,
          leading: IconButton(
            onPressed: () => context.pop(),
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 8)
                  ]),
              child: const Icon(Icons.arrow_back_ios_new_rounded,
                  size: 18, color: AppColors.textPrimary),
            ),
          ),
          actions: [
            IconButton(
              onPressed: () => setState(() => _isFavourited = !_isFavourited),
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8)
                    ]),
                child: Icon(
                    _isFavourited ? Icons.favorite : Icons.favorite_border,
                    size: 20,
                    color: _isFavourited
                        ? Colors.red.shade400
                        : Colors.grey.shade600),
              ),
            ),
            const SizedBox(width: 8),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(children: [
              // Banner
              SizedBox(
                width: double.infinity,
                height: 260,
                child: menu.bannerUrl != null
                    ? discoveryRemoteOrAssetImage(menu.bannerUrl,
                        fit: BoxFit.cover,
                        error: (_, __, ___) => Container(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            child: const Center(
                                child: Icon(Icons.restaurant,
                                    size: 48, color: AppColors.primary))))
                    : Container(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        child: const Center(
                            child: Icon(Icons.restaurant,
                                size: 48, color: AppColors.primary))),
              ),
              // Gradient overlay
              Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                      height: 100,
                      decoration: BoxDecoration(
                          gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.5)
                          ])))),
              // Logo overlay
              Positioned(
                bottom: 16,
                left: 16,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 8)
                      ]),
                  child: Center(
                      child: Text(
                          menu.businessName.isNotEmpty
                              ? menu.businessName.substring(0, 1)
                              : '?',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary))),
                ),
              ),
            ]),
          ),
        ),
        // Vendor Info
        SliverToBoxAdapter(child: _buildVendorInfo(menu)),
        // Search bar
        SliverToBoxAdapter(child: _buildSearchHint(menu)),
        // Category tabs (sticky)
        SliverPersistentHeader(
            pinned: true,
            delegate: _CategoryTabDelegate(
              categories: menu.categories,
              activeIndex: _activeCategoryIndex,
              onTap: _scrollToCategory,
            )),
        // Menu items
        ...List.generate(menu.categories.length, (catIdx) {
          final cat = menu.categories[catIdx];
          return SliverToBoxAdapter(
            key: _categoryKeys.length > catIdx ? _categoryKeys[catIdx] : null,
            child: _buildCategorySection(cat),
          );
        }),
        const SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }

  Widget _buildVendorInfo(VendorMenuModel menu) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(menu.businessName,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary))),
        ]),
        const SizedBox(height: 4),
        Text(
          '${menu.cuisine ?? "Multi-Cuisine"}',
          style: AppTextStyles.bodyMedium
              .copyWith(color: Colors.grey.shade500, fontSize: 14),
        ),
        const SizedBox(height: 8),
        // Rating + Wait + Distance
        Row(children: [
          Icon(Icons.star_rounded, size: 16, color: Colors.amber.shade700),
          const SizedBox(width: 3),
          Text('${menu.avgRating} (${menu.ratingCount}+)',
              style: GoogleFonts.manrope(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary)),
          _dot(),
          const Icon(Icons.schedule_rounded, size: 14, color: Colors.grey),
          const SizedBox(width: 3),
          Text('15-20 min',
              style: GoogleFonts.manrope(
                  fontSize: 13, color: Colors.grey.shade600)),
          _dot(),
          const Icon(Icons.place_rounded, size: 14, color: Colors.grey),
          const SizedBox(width: 3),
          Text('0.2 mi',
              style: GoogleFonts.manrope(
                  fontSize: 13, color: Colors.grey.shade600)),
        ]),
        const SizedBox(height: 10),
        // Status + Subsidy
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                color: menu.isOpen
                    ? AppColors.primary.withValues(alpha: 0.1)
                    : Colors.red.shade50,
                borderRadius: BorderRadius.circular(8)),
            child: Text(
              menu.isOpen
                  ? 'Open · Closes at ${menu.closingTime ?? "3 PM"}'
                  : 'Closed',
              style: GoogleFonts.manrope(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: menu.isOpen ? AppColors.primary : Colors.red.shade600),
            ),
          ),
          if (_isEmployee && menu.subsidyPerMeal != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8)),
              child: Text('₹${menu.subsidyPerMeal!.toInt()} subsidy',
                  style: GoogleFonts.manrope(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary)),
            ),
          ],
        ]),
      ]),
    );
  }

  Widget _buildSearchHint(VendorMenuModel menu) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
            color: AppColors.neutral,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200)),
        child: Row(children: [
          Icon(Icons.search_rounded, color: Colors.grey.shade400, size: 20),
          const SizedBox(width: 10),
          Text('Search ${menu.businessName} menu...',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: Colors.grey.shade400, fontSize: 13)),
        ]),
      ),
    );
  }

  Widget _buildCategorySection(MenuCategoryModel category) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      color: Colors.white,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text('${category.name}',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
        ),
        ...category.items.map((item) => _buildMenuItem(item)),
        const SizedBox(height: 8),
      ]),
    );
  }

  Widget _buildMenuItem(MenuItemModel item) {
    final isOOS = !item.isAvailable;
    return GestureDetector(
      onTap: () => showItemDetailSheet(context,
          item: item, vendorName: _menu?.businessName ?? ''),
      child: Opacity(
        opacity: isOOS ? 0.5 : 1.0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Left: Details
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Food type indicator
                    Row(children: [
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                            border: Border.all(
                                color: _foodTypeColor(item.foodType),
                                width: 1.5),
                            borderRadius: BorderRadius.circular(4)),
                        child: Center(
                            child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                    color: _foodTypeColor(item.foodType),
                                    shape: BoxShape.circle))),
                      ),
                      const SizedBox(width: 6),
                      Text(
                          item.foodType == 'NON_VEG'
                              ? 'Non-Veg'
                              : item.foodType == 'VEGAN'
                                  ? 'Vegan'
                                  : item.foodType == 'JAIN'
                                      ? 'Jain'
                                      : 'Veg',
                          style: GoogleFonts.manrope(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _foodTypeColor(item.foodType))),
                      const Spacer(),
                      Text(
                          '₹${item.basePrice.toStringAsFixed(item.basePrice.truncateToDouble() == item.basePrice ? 0 : 2)}',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary)),
                    ]),
                    const SizedBox(height: 6),
                    Text(item.name,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary)),
                    if (item.description != null) ...[
                      const SizedBox(height: 3),
                      Text(item.description!,
                          style: AppTextStyles.bodyMedium.copyWith(
                              color: Colors.grey.shade500,
                              fontSize: 12,
                              height: 1.3),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ],
                    const SizedBox(height: 8),
                    // Nutrition badges
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      if (item.attributes?.proteinG != null)
                        _nutritionBadge('${item.attributes!.proteinG}g Protein',
                            Icons.fitness_center_rounded),
                      if (item.attributes?.caloriesKcal != null)
                        _nutritionBadge('${item.attributes!.caloriesKcal} kcal',
                            Icons.local_fire_department_rounded),
                      if (item.foodType == 'VEGAN')
                        _nutritionBadge('Vegan', Icons.eco_rounded),
                      if (item.hasVariants)
                        _nutritionBadge('Customisable ▼', Icons.tune_rounded),
                    ]),
                    if (isOOS) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                            color: Colors.grey.shade800,
                            borderRadius: BorderRadius.circular(6)),
                        child: Text('OUT OF STOCK',
                            style: GoogleFonts.manrope(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.5)),
                      ),
                    ],
                  ]),
            ),
            const SizedBox(width: 12),
            // Right: Image + Add button
            SizedBox(
              width: 90,
              child: Stack(alignment: Alignment.bottomRight, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 90,
                    height: 90,
                    child: item.imageUrl != null
                        ? discoveryRemoteOrAssetImage(item.imageUrl,
                            fit: BoxFit.cover,
                            error: (_, __, ___) => Container(
                                color: Colors.grey.shade100,
                                child: Icon(Icons.restaurant,
                                    color: Colors.grey.shade300)))
                        : Container(
                            color: Colors.grey.shade100,
                            child: Icon(Icons.restaurant,
                                color: Colors.grey.shade300)),
                  ),
                ),
                if (!isOOS)
                  Positioned(
                    bottom: -4,
                    right: 8,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2))
                          ]),
                      child: const Icon(Icons.add_rounded,
                          color: Colors.white, size: 20),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _nutritionBadge(String text, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: Colors.grey.shade100, borderRadius: BorderRadius.circular(6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 12, color: Colors.grey.shade600),
        const SizedBox(width: 4),
        Text(text,
            style: GoogleFonts.manrope(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600)),
      ]),
    );
  }

  Widget _dot() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text('·',
          style: TextStyle(color: Colors.grey.shade400, fontSize: 16)));
}

// ── Sticky Category Tab Delegate ────────────────────────────────────

class _CategoryTabDelegate extends SliverPersistentHeaderDelegate {
  final List<MenuCategoryModel> categories;
  final int activeIndex;
  final void Function(int) onTap;

  _CategoryTabDelegate(
      {required this.categories,
      required this.activeIndex,
      required this.onTap});

  @override
  double get minExtent => 52;
  @override
  double get maxExtent => 52;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final isActive = index == activeIndex;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => onTap(index),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isActive ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color:
                          isActive ? AppColors.primary : Colors.grey.shade300),
                ),
                child: Text(
                  categories[index].name,
                  style: GoogleFonts.manrope(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isActive ? Colors.white : Colors.grey.shade700),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _CategoryTabDelegate oldDelegate) =>
      oldDelegate.activeIndex != activeIndex;
}
