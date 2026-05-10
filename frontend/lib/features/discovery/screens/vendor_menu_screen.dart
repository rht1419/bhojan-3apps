import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/config/app_config.dart';
import '../../../core/realtime/menu_oos_realtime.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/filter_state.dart';
import '../models/vendor_menu_model.dart';
import '../providers/location_provider.dart';
import '../utils/discovery_context.dart';
import '../services/discovery_service.dart';
import '../../cart/providers/cart_provider.dart';
import '../../cart/widgets/item_detail_sheet.dart' as new_sheet;
import '../../cart/models/cart_model.dart' as cart_models;
import '../widgets/discovery_remote_image.dart';

class VendorMenuScreen extends ConsumerStatefulWidget {
  final String vendorId;
  /// When EP-51 returns categories only, list entry passes name via route `extra`.
  final String? initialBusinessName;

  const VendorMenuScreen({
    super.key,
    required this.vendorId,
    this.initialBusinessName,
  });

  @override
  ConsumerState<VendorMenuScreen> createState() => _VendorMenuScreenState();
}

enum _VendorMenuSort {
  priceLow,
  healthy,
}

class _VendorMenuScreenState extends ConsumerState<VendorMenuScreen> {
  VendorMenuModel? _menu;
  bool _isLoading = true;
  bool _isFavourited = false;
  String? _tenantId; // cached for passing to ItemDetailSheet
  int _activeCategoryIndex = 0;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _menuSearchController = TextEditingController();
  final List<GlobalKey> _categoryKeys = [];
  String _menuSearchQuery = '';
  String? _menuFoodTypeFilter;
  _VendorMenuSort? _menuSort;
  MenuOosRealtimeSubscription? _menuOosSub;

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  @override
  void dispose() {
    final oos = _menuOosSub;
    _menuOosSub = null;
    oos?.cancel();
    _scrollController.dispose();
    _menuSearchController.dispose();
    super.dispose();
  }

  void _detachMenuOos() {
    final oos = _menuOosSub;
    _menuOosSub = null;
    oos?.cancel();
  }

  void _attachMenuOosIfReady() {
    _detachMenuOos();
    if (!AppConfig.supabaseRealtimeEnabled) return;
    _menuOosSub = MenuOosRealtimeSubscription.subscribe(
      vendorProfileId: widget.vendorId,
      onAvailability: _applyMenuOos,
      onVendorStatus: (isOpen) {
        if (!mounted || _menu == null) return;
        setState(() {
          _menu = _menu!.copyWith(isOpen: isOpen);
        });
      },
    );
  }

  void _applyMenuOos(String itemId, bool isAvailable) {
    if (!mounted || _menu == null) return;
    setState(() {
      for (final cat in _menu!.categories) {
        for (final item in cat.items) {
          if (item.id == itemId) {
            item.isAvailable = isAvailable;
            return;
          }
        }
      }
    });
  }

  bool get _hasActiveMenuFilters =>
      _menuFoodTypeFilter != null || _menuSort != null;

  /// Client-side filter (EP-51 menu is loaded once; search + filters are local).
  List<MenuCategoryModel> _filteredCategories(VendorMenuModel menu) {
    final q = _menuSearchQuery.trim().toLowerCase();

    List<MenuItemModel> filterAndSortItems(List<MenuItemModel> items) {
      var list = items.where((it) {
        if (_menuFoodTypeFilter != null && it.foodType != _menuFoodTypeFilter) return false;
        if (q.isEmpty) return true;
        final name = it.name.toLowerCase();
        final desc = (it.description ?? '').toLowerCase();
        return name.contains(q) || desc.contains(q);
      }).toList();

      switch (_menuSort) {
        case _VendorMenuSort.priceLow:
          list.sort((a, b) => a.basePrice.compareTo(b.basePrice));
          break;
        case _VendorMenuSort.healthy:
          list.sort((a, b) {
            final aScore = (a.attributes?.caloriesKcal ?? 1 << 30) - ((a.attributes?.proteinG ?? 0) * 10);
            final bScore = (b.attributes?.caloriesKcal ?? 1 << 30) - ((b.attributes?.proteinG ?? 0) * 10);
            return aScore.compareTo(bScore);
          });
          break;
        case null:
          break;
      }
      return list;
    }

    if (q.isEmpty && !_hasActiveMenuFilters) return menu.categories;

    final filtered = menu.categories
        .map((cat) {
          final items = filterAndSortItems(cat.items);
          return MenuCategoryModel(
            id: cat.id,
            name: cat.name,
            displayOrder: cat.displayOrder,
            items: items,
          );
        })
        .where((c) => c.items.isNotEmpty)
        .toList();

    // Keep sectioned UI, but also reorder sections when sort is applied
    // so users clearly see global low->high behavior across categories.
    switch (_menuSort) {
      case _VendorMenuSort.priceLow:
        filtered.sort((a, b) {
          final aMin = a.items.map((e) => e.basePrice).reduce((x, y) => x < y ? x : y);
          final bMin = b.items.map((e) => e.basePrice).reduce((x, y) => x < y ? x : y);
          return aMin.compareTo(bMin);
        });
        break;
      case _VendorMenuSort.healthy:
        int score(MenuItemModel item) =>
            (item.attributes?.caloriesKcal ?? (1 << 30)) - ((item.attributes?.proteinG ?? 0) * 10);
        filtered.sort((a, b) {
          final aBest = a.items.map(score).reduce((x, y) => x < y ? x : y);
          final bBest = b.items.map(score).reduce((x, y) => x < y ? x : y);
          return aBest.compareTo(bBest);
        });
        break;
      case null:
        break;
    }

    return filtered;
  }

  void _syncCategoryKeysFromFiltered(List<MenuCategoryModel> filtered) {
    _categoryKeys
      ..clear()
      ..addAll(List.generate(filtered.length, (_) => GlobalKey()));
    if (filtered.isEmpty) {
      _activeCategoryIndex = 0;
    } else if (_activeCategoryIndex >= filtered.length) {
      _activeCategoryIndex = filtered.length - 1;
    }
  }

  void _onMenuSearchChanged(String value) {
    setState(() {
      _menuSearchQuery = value;
      if (_menu == null) return;
      _syncCategoryKeysFromFiltered(_filteredCategories(_menu!));
    });
  }

  void _setQuickFilter(String? foodType) {
    setState(() {
      _menuFoodTypeFilter = _menuFoodTypeFilter == foodType ? null : foodType;
      if (_menu != null) {
        _syncCategoryKeysFromFiltered(_filteredCategories(_menu!));
      }
    });
  }

  Future<void> _openFilterSheet() async {
    final initial = FilterState(
      foodType: _menuFoodTypeFilter,
      isOpenOnly: false,
      sortBy: _menuSort == _VendorMenuSort.priceLow
          ? 'price_asc'
          : _menuSort == _VendorMenuSort.healthy
                  ? 'healthy'
                  : null,
    );
    final result = await _showMenuFilterBottomSheet(context, initial: initial);
    if (result == null) return;
    setState(() {
      _menuFoodTypeFilter = result.foodType;
      _menuSort = switch (result.sortBy) {
        'price_asc' => _VendorMenuSort.priceLow,
        'healthy' => _VendorMenuSort.healthy,
        _ => null,
      };
      if (_menu != null) {
        _syncCategoryKeysFromFiltered(_filteredCategories(_menu!));
      }
    });
  }

  void _clearSearchAndFilters() {
    _menuSearchController.clear();
    setState(() {
      _menuSearchQuery = '';
      _menuFoodTypeFilter = null;
      _menuSort = null;
      if (_menu != null) {
        _syncCategoryKeysFromFiltered(_filteredCategories(_menu!));
      }
    });
  }

  bool get _isEmployee => ref.read(authNotifierProvider).user?.role == 'USER';

  String _resolveBusinessName(VendorMenuModel menu) {
    final raw = menu.businessName.trim();
    if (raw.isNotEmpty && raw != 'Menu') return menu.businessName;
    final initial = widget.initialBusinessName?.trim();
    if (initial != null && initial.isNotEmpty) return initial;
    return raw.isEmpty ? 'Vendor' : menu.businessName;
  }

  VendorMenuModel _withResolvedName(VendorMenuModel menu) {
    final name = _resolveBusinessName(menu);
    return VendorMenuModel(
      vendorId: menu.vendorId,
      businessName: name,
      bannerUrl: menu.bannerUrl,
      logoUrl: menu.logoUrl,
      cuisine: menu.cuisine,
      avgRating: menu.avgRating,
      ratingCount: menu.ratingCount,
      isOpen: menu.isOpen,
      acceptsOrders: menu.acceptsOrders,
      closingTime: menu.closingTime,
      subsidyPerMeal: menu.subsidyPerMeal,
      categories: menu.categories,
    );
  }

  Future<void> _refreshFavouriteFlag() async {
    try {
      final service = ref.read(discoveryServiceProvider);
      final favs = await service.getFavourites();
      final ids = favs.map((v) => v.vendorProfileId).where((id) => id.isNotEmpty).toSet();
      if (mounted) setState(() => _isFavourited = ids.contains(widget.vendorId));
    } catch (_) {
      if (mounted) setState(() => _isFavourited = false);
    }
  }

  Future<void> _toggleMenuFavourite() async {
    final next = !_isFavourited;
    setState(() => _isFavourited = next);
    try {
      final service = ref.read(discoveryServiceProvider);
      if (next) {
        await service.addFavourite(vendorProfileId: widget.vendorId);
      } else {
        await service.removeFavourite(vendorProfileId: widget.vendorId);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isFavourited = !next);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update favourites. Try again.'),
          ),
        );
      }
    }
  }

  String _fmtTime(String? hhmm) {
    if (hhmm == null) return '';
    final parts = hhmm.split(':');
    if (parts.length < 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final period = h >= 12 ? 'PM' : 'AM';
    final displayH = h % 12 == 0 ? 12 : h % 12;
    return m == 0 ? '$displayH $period' : '$displayH:${m.toString().padLeft(2, '0')} $period';
  }

  Future<void> _loadMenu() async {
    setState(() => _isLoading = true);
    try {
      final service = ref.read(discoveryServiceProvider);
      final user = ref.read(authNotifierProvider).user;
      final loc = ref.read(locationNotifierProvider).savedLocation;
      final tenantId = discoveryTenantId(user, loc);
      _tenantId = tenantId;
      final menuRaw = await service.getVendorMenu(
        vendorProfileId: widget.vendorId,
        tenantId: tenantId,
      );
      final menu = _withResolvedName(menuRaw);
      if (mounted) {
        setState(() {
          _menu = menu;
          _isLoading = false;
          _menuSearchQuery = '';
          _menuSearchController.clear();
          _menuFoodTypeFilter = null;
          _menuSort = null;
          _categoryKeys.clear();
          for (var _ in menu.categories) {
            _categoryKeys.add(GlobalKey());
          }
          _activeCategoryIndex = 0;
        });
        await _refreshFavouriteFlag();
        _attachMenuOosIfReady();
      }
    } catch (e) {
      if (mounted) {
        _detachMenuOos();
        setState(() => _isLoading = false);
      }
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
    final shouldShowLoading = _isLoading || _menu == null;
    return Scaffold(
      backgroundColor: AppColors.neutral,
      body: Stack(
        children: [
          shouldShowLoading ? _buildSkeletonOrError() : _buildContent(),
          _buildCartStickyBar(),
        ],
      ),
    );
  }

  Widget _buildSkeletonOrError() {
    if (_isLoading) return _buildSkeleton();
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off_rounded, size: 48, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(
                'Could not load menu right now.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadMenu,
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCartStickyBar() {
    final cartState = ref.watch(cartProvider);
    return cartState.when(
      data: (cart) {
        if (cart == null || cart.items.isEmpty) return const SizedBox.shrink();
        return Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
            decoration: BoxDecoration(
              color: AppColors.primary,
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -4)),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${cart.items.length} ITEM${cart.items.length > 1 ? 'S' : ''}', 
                         style: AppTextStyles.labelMedium.copyWith(color: Colors.white70)),
                    Text('₹${cart.subtotal.toStringAsFixed(2)}', 
                         style: AppTextStyles.labelLarge.copyWith(color: Colors.white, fontSize: 16)),
                  ],
                ),
                TextButton(
                  onPressed: () => context.push('/cart'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('View Cart', style: AppTextStyles.labelLarge.copyWith(color: Colors.white)),
                      const SizedBox(width: 4),
                      const Icon(Icons.shopping_bag_outlined, color: Colors.white, size: 18),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildSkeleton() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
            ],
          ),
        ),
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
    final menu = _menu;
    if (menu == null) return _buildSkeletonOrError();
    final categories = _filteredCategories(menu);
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
              onPressed: () {
                final tid = _tenantId;
                if (tid != null && tid.isNotEmpty) {
                  ref.read(cartProvider.notifier).loadCart(
                        vendorId: widget.vendorId,
                        tenantId: tid,
                      );
                }
                context.push('/cart');
              },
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
                child: const Icon(
                  Icons.shopping_cart_outlined,
                  size: 20,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            IconButton(
              onPressed: _toggleMenuFavourite,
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
                  _isFavourited ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  size: 20,
                  color: _isFavourited
                      ? const Color(0xFFE53935)
                      : Colors.grey.shade600,
                ),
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
              // Logo + vendor name on hero (readable on gradient)
              Positioned(
                bottom: 16,
                left: 16,
                right: 16,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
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
                      clipBehavior: Clip.antiAlias,
                      child: menu.logoUrl != null
                          ? Image.network(
                              menu.logoUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Center(
                                child: Text(
                                  menu.businessName.isNotEmpty ? menu.businessName.substring(0, 1) : '?',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primary),
                                ),
                              ),
                            )
                          : Center(
                              child: Text(
                                menu.businessName.isNotEmpty ? menu.businessName.substring(0, 1) : '?',
                                style: GoogleFonts.plusJakartaSans(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primary),
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        menu.businessName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.15,
                          shadows: const [
                            Shadow(
                                color: Color(0x80000000),
                                blurRadius: 10,
                                offset: Offset(0, 1)),
                            Shadow(
                                color: Color(0x66000000),
                                blurRadius: 4,
                                offset: Offset(0, 2)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ]),
          ),
        ),
        // Vendor Info
        SliverToBoxAdapter(child: _buildVendorInfo(menu)),
        // Search bar
        SliverToBoxAdapter(child: _buildMenuSearchBar(menu)),
        if (categories.isEmpty &&
            (_menuSearchQuery.trim().isNotEmpty || _hasActiveMenuFilters))
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 48),
              child: Center(
                child: Text(
                  _menuSearchQuery.trim().isNotEmpty
                      ? 'No dishes match "${_menuSearchQuery.trim()}".\nTry another search or adjust filters.'
                      : 'No dishes match your filters.\nTry clearing filters or different options.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: Colors.grey.shade600, height: 1.4),
                ),
              ),
            ),
          ),
        // Category tabs (sticky)
        if (categories.isNotEmpty)
          SliverPersistentHeader(
              pinned: true,
              delegate: _CategoryTabDelegate(
                categories: categories,
                activeIndex: _activeCategoryIndex,
                onTap: _scrollToCategory,
              )),
        if (!menu.isOpen)
          SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.storefront_outlined, color: Colors.red.shade600, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'This vendor is currently closed. You can browse the menu but cannot place orders.',
                      style: TextStyle(color: Colors.red.shade700, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
        // Menu items
        ...List.generate(categories.length, (catIdx) {
          final cat = categories[catIdx];
          return SliverToBoxAdapter(
            key: _categoryKeys.length > catIdx ? _categoryKeys[catIdx] : null,
            child: _buildCategorySection(menu, cat),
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
          menu.cuisine ?? 'Multi-Cuisine',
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
                  ? 'Open · Closes at ${_fmtTime(menu.closingTime)}'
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

  Widget _buildMenuSearchBar(VendorMenuModel menu) {
    final showClearRow = _menuSearchQuery.trim().isNotEmpty || _hasActiveMenuFilters;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _menuSearchController,
              onChanged: _onMenuSearchChanged,
              textInputAction: TextInputAction.search,
              style: AppTextStyles.bodyMedium.copyWith(fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search ${menu.businessName} menu…',
                hintStyle: AppTextStyles.bodyMedium
                    .copyWith(color: Colors.grey.shade400, fontSize: 13),
                prefixIcon: Icon(Icons.search_rounded,
                    color: Colors.grey.shade400, size: 22),
                suffixIcon: _menuSearchQuery.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: Icon(Icons.close_rounded,
                            color: Colors.grey.shade500),
                        onPressed: () {
                          _menuSearchController.clear();
                          _onMenuSearchChanged('');
                        },
                      ),
                filled: true,
                fillColor: AppColors.neutral,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: AppColors.primary, width: 1.2),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _menuFilterChip('Filters ▼', null, isMain: true),
                  _menuFilterChip('Vegan', 'VEGAN'),
                  _menuFilterChip('Veg', 'VEG'),
                  _menuFilterChip('Non-Veg', 'NON_VEG'),
                  _menuFilterChip('Jain', 'JAIN'),
                ],
              ),
            ),
          ),
          if (showClearRow)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 16, top: 4),
                child: TextButton(
                  onPressed: _clearSearchAndFilters,
                  child: Text(
                    'Clear all',
                    style: GoogleFonts.manrope(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _menuFilterChip(String label, String? type, {bool isMain = false}) {
    final isActive = isMain ? _hasActiveMenuFilters : _menuFoodTypeFilter == type;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: isMain ? _openFilterSheet : () => _setQuickFilter(type),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isMain
                ? const Color(0xFF2D6A4F)
                : (isActive ? AppColors.primary : Colors.white),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isMain
                  ? const Color(0xFF2D6A4F)
                  : (isActive ? AppColors.primary : Colors.grey.shade300),
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.manrope(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isMain || isActive ? Colors.white : Colors.grey.shade700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategorySection(VendorMenuModel menu, MenuCategoryModel category) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      color: Colors.white,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(category.name,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
        ),
        ...category.items.map((item) => _buildMenuItem(item, acceptsOrders: menu.acceptsOrders, isOpen: menu.isOpen)),
        const SizedBox(height: 8),
      ]),
    );
  }

  Widget _buildMenuItem(MenuItemModel item, {bool acceptsOrders = true, bool isOpen = true}) {
    final isOOS = !item.isAvailable;
    final isBlocked = isOOS || !acceptsOrders || !isOpen;
    return GestureDetector(
      onTap: () async {
        if (isOOS) return;
        if (!isOpen) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This vendor is currently closed.'),
              duration: Duration(seconds: 2),
            ),
          );
          return;
        }
        if (!acceptsOrders) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This vendor is not accepting orders right now.'),
              duration: Duration(seconds: 2),
            ),
          );
          return;
        }
        final user = ref.read(authNotifierProvider).user;
        final loc = ref.read(locationNotifierProvider).savedLocation;
        final resolvedTenantId = (_tenantId != null && _tenantId!.isNotEmpty)
            ? _tenantId
            : discoveryTenantId(user, loc);
        final added = await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => new_sheet.ItemDetailSheet(
            menuId: item.id,
            itemName: item.name,
            itemBasePrice: item.basePrice,
            isVeg: item.foodType != 'NON_VEG',
            availableVariants: item.variants.map((v) => cart_models.Variant(id: v.id, name: v.name, price: item.basePrice + v.priceAdjustment)).toList(),
            availableAddOns: item.addons.map((a) => cart_models.AddOn(id: a.id, name: a.name, price: a.price)).toList(),
            vendorId: widget.vendorId,
            tenantId: resolvedTenantId,
          ),
        );
        if (!mounted) return;
        if (added == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${item.name} added to cart'),
              duration: const Duration(milliseconds: 1400),
            ),
          );
        }
      },
      child: Opacity(
        opacity: isBlocked ? 0.5 : 1.0,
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
                if (!isBlocked)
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

Future<FilterState?> _showMenuFilterBottomSheet(
  BuildContext context, {
  FilterState initial = FilterState.empty,
}) {
  return showModalBottomSheet<FilterState>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _MenuFilterSheet(initial: initial),
  );
}

class _MenuFilterSheet extends StatefulWidget {
  final FilterState initial;
  const _MenuFilterSheet({required this.initial});

  @override
  State<_MenuFilterSheet> createState() => _MenuFilterSheetState();
}

class _MenuFilterSheetState extends State<_MenuFilterSheet> {
  late String? _foodType;
  late String? _sortBy;

  @override
  void initState() {
    super.initState();
    _foodType = widget.initial.foodType;
    _sortBy = widget.initial.sortBy;
  }

  void _reset() => setState(() {
        _foodType = null;
        _sortBy = null;
      });

  void _apply() {
    Navigator.pop(
      context,
      FilterState(foodType: _foodType, isOpenOnly: false, sortBy: _sortBy),
    );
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
        _sectionTitle('Sort By'),
        const SizedBox(height: 10),
        _sortRadio('Price (Low to High)', 'price_asc'),
        _sortRadio('Low Calorie / More Protein', 'healthy'),
        const SizedBox(height: 24),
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
                        decoration: const BoxDecoration(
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
      oldDelegate.activeIndex != activeIndex ||
      oldDelegate.categories.length != categories.length ||
      oldDelegate.categories.map((c) => c.name).join('\u0001') !=
          categories.map((c) => c.name).join('\u0001');
}
