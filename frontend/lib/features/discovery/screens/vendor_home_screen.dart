import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../auth/providers/auth_provider.dart';
import '../../notifications/providers/notifications_provider.dart';
import '../models/vendor_card_model.dart';
import '../models/promotion_model.dart';
import '../providers/location_provider.dart';
import '../utils/discovery_context.dart';
import '../providers/vendor_list_provider.dart';
import '../services/discovery_service.dart';
import '../../cart/providers/cart_provider.dart';
import '../widgets/vendor_card.dart';
import '../widgets/promotion_carousel.dart';
import '../widgets/filter_chip_row.dart';
import '../widgets/discovery_remote_image.dart';

class VendorHomeScreen extends ConsumerStatefulWidget {
  const VendorHomeScreen({super.key});

  @override
  ConsumerState<VendorHomeScreen> createState() => _VendorHomeScreenState();
}

class _VendorHomeScreenState extends ConsumerState<VendorHomeScreen> {
  VendorFilter _activeFilter = VendorFilter.all;
  List<VendorCardModel> _vendors = [];
  List<VendorCardModel> _recentVendors = [];
  List<PromotionModel> _promotions = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isFetching = false; // Guard for concurrent fetches

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  String get _locationName {
    final loc = ref.read(locationNotifierProvider).savedLocation;
    if (loc != null) {
      final name = loc.siteName;
      return name.length > 18 ? '${name.substring(0, 18)}...' : name;
    }
    return 'Select Location';
  }

  String get _tenantId {
    final user = ref.read(authNotifierProvider).user;
    final loc = ref.read(locationNotifierProvider).savedLocation;
    return discoveryTenantId(user, loc);
  }

  String get _siteId {
    final user = ref.read(authNotifierProvider).user;
    final loc = ref.read(locationNotifierProvider).savedLocation;
    return discoverySiteId(user, loc);
  }

  bool get _isEmployee {
    return ref.read(authNotifierProvider).user?.role == 'USER';
  }

  Future<Set<String>> _fetchFavouriteVendorIds(
      DiscoveryServiceInterface service) async {
    try {
      final favs = await service.getFavourites();
      return favs.map((v) => v.vendorProfileId).where((id) => id.isNotEmpty).toSet();
    } catch (_) {
      return {};
    }
  }

  void _applyFavouriteFlags(
      Iterable<VendorCardModel> vendors, Set<String> favouriteIds) {
    for (final v in vendors) {
      v.isFavourited = favouriteIds.contains(v.vendorProfileId);
    }
  }

  Future<void> _loadData() async {
    if (_isFetching) return;
    _isFetching = true;
    var keepLoadingForRestore = false;
    if (mounted && _vendors.isEmpty) {
      setState(() => _isLoading = true);
    }
    try {
      final service = ref.read(discoveryServiceProvider);
      final tenantId = _tenantId;
      final siteId = _siteId;
      final auth = ref.read(authNotifierProvider);
      final user = auth.user;
      final locationState = ref.read(locationNotifierProvider);
      final loc = locationState.savedLocation;

      // ── DEBUG: Remove after fix ──
      debugPrint('[VendorHome] _loadData called');
      debugPrint('[VendorHome] user.role=${user?.role}, user.tenantId=${user?.tenantId}');
      debugPrint('[VendorHome] savedLocation: tenantId=${loc?.tenantId}, siteId=${loc?.siteId}, siteName=${loc?.siteName}');
      debugPrint('[VendorHome] resolved tenantId=$tenantId, siteId=$siteId');

      if (tenantId.isEmpty || siteId.isEmpty) {
        debugPrint('[VendorHome] WAITING: tenantId or siteId is empty');
        // On hard browser refresh the home screen can build before auth and
        // saved location have been restored from storage. Do not clear cafes in
        // that transient state; listeners below will call _loadData again when
        // auth/location finishes loading.
        final stillRestoring = auth.status == AuthStatus.initial ||
            auth.status == AuthStatus.loading ||
            locationState.isLoading;
        if (mounted) {
          setState(() {
            if (!stillRestoring) {
              _vendors = [];
              _promotions = [];
              _recentVendors = [];
            }
            keepLoadingForRestore = stillRestoring && _vendors.isEmpty;
            _isLoading = keepLoadingForRestore;
          });
        }
        return;
      }

      debugPrint('[VendorHome] Calling API: /tenants/$tenantId/sites/$siteId/vendors');
      final results = await Future.wait([
        service.getVendors(tenantId: tenantId, siteId: siteId),
        service.getPromotions(tenantId: tenantId, siteId: siteId),
      ]);
      final vendors = results[0] as List<VendorCardModel>;
      debugPrint('[VendorHome] API returned ${vendors.length} vendors');
      final favouriteIds = await _fetchFavouriteVendorIds(service);
      _applyFavouriteFlags(vendors, favouriteIds);
      List<VendorCardModel> recent = [];
      if (_isEmployee && tenantId.isNotEmpty) {
        recent = await service.getRecentVendors(tenantId: tenantId);
        _applyFavouriteFlags(recent, favouriteIds);
      }
      if (recent.isEmpty && vendors.isNotEmpty) {
        recent = vendors.take(5).toList();
      }

      if (mounted) {
        setState(() {
          _vendors = vendors;
          _promotions = results[1] as List<PromotionModel>;
          _recentVendors = recent;
          _isLoading = false;
        });

        // Track impressions for all loaded promotions
        for (final promo in _promotions) {
          service.trackPromotionImpression(promotionId: promo.id);
        }
      }
    } catch (e) {
      debugPrint('[VendorHome] load failed: $e');
      if (mounted && _vendors.isEmpty) {
        setState(() => _isLoading = false);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = keepLoadingForRestore;
          _isFetching = false;
        });
      }
    }
  }

  Future<void> _onRefresh() async {
    setState(() => _isRefreshing = true);
    await _loadData();
    setState(() => _isRefreshing = false);
  }

  void _onFilterChanged(VendorFilter filter) async {
    setState(() {
      _activeFilter = filter;
      _isLoading = true;
    });

    try {
      final service = ref.read(discoveryServiceProvider);
      String? foodType;
      bool? isOpen;
      String? sortBy;

      switch (filter) {
        case VendorFilter.openNow:
          isOpen = true;
          break;
        case VendorFilter.veg:
          foodType = 'VEG';
          break;
        case VendorFilter.nonVeg:
          foodType = 'NON_VEG';
          break;
        case VendorFilter.topRated:
          sortBy = 'rating';
          break;
        case VendorFilter.all:
          break;
      }

      final tid = _tenantId;
      final sid = _siteId;
      if (tid.isEmpty || sid.isEmpty) {
        if (mounted) {
          setState(() {
            _vendors = [];
            _isLoading = false;
          });
        }
        return;
      }

      final vendors = await service.getVendors(
        tenantId: tid,
        siteId: sid,
        foodType: foodType,
        isOpen: isOpen,
        sortBy: sortBy,
      );
      final favouriteIds = await _fetchFavouriteVendorIds(service);
      _applyFavouriteFlags(vendors, favouriteIds);

      if (mounted) {
        setState(() {
          _vendors = vendors;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openFavouritesAndRefresh() async {
    await context.push('/favourites');
    if (mounted) await _loadData();
  }

  void _toggleFavourite(VendorCardModel vendor) async {
    // Optimistic update
    setState(() {
      vendor.isFavourited = !vendor.isFavourited;
    });

    try {
      final service = ref.read(discoveryServiceProvider);
      if (vendor.isFavourited) {
        await service.addFavourite(vendorProfileId: vendor.vendorProfileId);
      } else {
        await service.removeFavourite(vendorProfileId: vendor.vendorProfileId);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          vendor.isFavourited = !vendor.isFavourited;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update favourites. Try again.'),
          ),
        );
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    ref.listen(authNotifierProvider, (prev, next) {
      if (prev?.status != next.status || prev?.user?.id != next.user?.id) {
        _loadData();
      }
    });

    ref.listen(locationNotifierProvider, (prev, next) {
      final prevSite = prev?.savedLocation?.siteId;
      final nextSite = next.savedLocation?.siteId;
      final prevTenant = prev?.savedLocation?.tenantId;
      final nextTenant = next.savedLocation?.tenantId;
      if (prevSite != nextSite ||
          prevTenant != nextTenant ||
          prev?.isLoading != next.isLoading) {
        _loadData();
      }
    });

    return Scaffold(
      backgroundColor: AppColors.neutral,
      body: SafeArea(
        child: Stack(
          children: [
            RefreshIndicator(
              onRefresh: _onRefresh,
              color: AppColors.primary,
              child: CustomScrollView(
                slivers: [
                  // ── App Bar ──────────────────────────────
                  _buildSliverAppBar(),
                  // ── Body Content ─────────────────────────
                  SliverToBoxAdapter(
                    child: _isLoading && !_isRefreshing
                        ? _buildLoadingSkeleton()
                        : _buildContent(),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 80)),
                ],
              ),
            ),
            _buildCartStickyBar(),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.primary,
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, -4)),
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

  // ── App Bar ───────────────────────────────────────────────────────

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      floating: true,
      snap: true,
      backgroundColor: Colors.white,
      elevation: 0,
      automaticallyImplyLeading: false,
      toolbarHeight: 64,
      title: GestureDetector(
        onTap: () => context.push('/location-select'),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.location_on_rounded,
                  color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Office Dining',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade500,
                    ),
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _locationName,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded,
                          size: 20, color: AppColors.textPrimary),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        Consumer(
          builder: (context, ref, _) {
            final unreadCount = ref.watch(unreadNotificationsCountProvider);
            return Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.notifications_outlined, color: AppColors.textPrimary),
                  onPressed: () => context.push('/notifications'),
                ),
                if (unreadCount > 0)
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.orange,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 8,
                        minHeight: 8,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        IconButton(
          icon: const Icon(Icons.search_rounded, color: AppColors.textPrimary),
          onPressed: () => context.push('/search'),
        ),
        IconButton(
          icon: const Icon(Icons.favorite_border_rounded,
              color: AppColors.textPrimary),
          onPressed: _openFavouritesAndRefresh,
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  // ── Loading Skeleton ──────────────────────────────────────────────

  Widget _buildLoadingSkeleton() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner skeleton
          _shimmerBox(width: double.infinity, height: 140, radius: 16),
          const SizedBox(height: 20),
          // Filter chips skeleton
          Row(
            children: List.generate(
                4,
                (i) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _shimmerBox(width: 80, height: 36, radius: 20),
                    )),
          ),
          const SizedBox(height: 24),
          // Vendor card skeletons
          ...List.generate(
              3,
              (_) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      children: [
                        _shimmerBox(
                            width: double.infinity, height: 160, radius: 18),
                        const SizedBox(height: 12),
                        _shimmerBox(width: 200, height: 20, radius: 8),
                        const SizedBox(height: 6),
                        _shimmerBox(width: 140, height: 14, radius: 8),
                      ],
                    ),
                  )),
        ],
      ),
    );
  }

  Widget _shimmerBox(
      {required double width, required double height, double radius = 12}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  // ── Content ───────────────────────────────────────────────────────

  Widget _buildContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),

        // ── Promotions Carousel ──────────────────────
        if (_promotions.isNotEmpty) ...[
          PromotionCarousel(
            promotions: _promotions,
            onTap: (promo) async {
              // 1. Track click
              final service = ref.read(discoveryServiceProvider);
              service.trackPromotionClick(promotionId: promo.id);

              // 2. Navigate based on target
              if (promo.vendorId != null) {
                context.push(
                  '/vendor-menu/${promo.vendorId}',
                  extra: {'vendorName': promo.vendorName ?? promo.title},
                );
              }
            },
          ),
          const SizedBox(height: 20),
        ],

        // ── Recently Ordered ────────────────────────
        _buildRecentlyOrdered(),

        // ── Filter Chips ────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilterChipRow(
            activeFilter: _activeFilter,
            onFilterChanged: _onFilterChanged,
          ),
        ),
        const SizedBox(height: 20),

        // ── Explore Food Counters ───────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Explore food counters',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 12),

        // ── Vendor Cards ────────────────────────────
        if (_vendors.isEmpty)
          _buildEmptyVendors()
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: _vendors.map((vendor) {
                return VendorCard(
                  vendor: vendor,
                  showSubsidy: _isEmployee,
                  onTap: () => context.push(
                    '/vendor-menu/${vendor.vendorProfileId}',
                    extra: {'vendorName': vendor.businessName},
                  ),
                  onFavouriteTap: () => _toggleFavourite(vendor),
                );
              }).toList(),
            ),
          ),

        // ── Footer ──────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Center(
            child: Text(
              'Showing all ${_vendors.length} vendors in your office zone',
              style: AppTextStyles.labelMedium.copyWith(
                color: Colors.grey.shade400,
                fontSize: 12,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  // ── Order Again (U-27) ─────────────────────────────────────────────

  Widget _buildRecentlyOrdered() {
    final recentVendors = _recentVendors;
    if (recentVendors.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Order Again',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 100,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: recentVendors.length,
            itemBuilder: (context, index) {
              final vendor = recentVendors[index];
              return _buildRecentItem(vendor);
            },
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildRecentItem(VendorCardModel vendor) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: GestureDetector(
        onTap: () => context.push(
          '/vendor-menu/${vendor.vendorProfileId}',
          extra: {'vendorName': vendor.businessName},
        ),
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.grey.shade200, width: 1.5),
                ),
                child: ClipOval(
                  child: vendor.logoUrl != null || vendor.bannerUrl != null
                      ? discoveryRemoteOrAssetImage(
                          vendor.logoUrl ?? vendor.bannerUrl,
                          fit: BoxFit.cover,
                          error: (_, __, ___) => Center(
                            child: Text(
                              vendor.businessName.isNotEmpty
                                  ? vendor.businessName[0]
                                  : '?',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary),
                            ),
                          ),
                        )
                      : Center(
                          child: Text(
                            vendor.businessName.isNotEmpty
                                ? vendor.businessName[0]
                                : '?',
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                vendor.businessName,
                style: GoogleFonts.manrope(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Empty State ───────────────────────────────────────────────────

  Widget _buildEmptyVendors() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.storefront_rounded,
                size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              'No cafeterias found',
              style: AppTextStyles.bodyMedium.copyWith(
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Try changing your location or filters',
              style: AppTextStyles.labelMedium
                  .copyWith(color: Colors.grey.shade400),
            ),
          ],
        ),
      ),
    );
  }

  // ── Bottom Navigation ─────────────────────────────────────────────

  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: 0,
        onTap: (index) {
          if (index == 1) {
            context.push('/orders');
          }
          if (index == 2) _openFavouritesAndRefresh();
          if (index == 3) context.push('/profile');
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        elevation: 0,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: Colors.grey.shade400,
        selectedLabelStyle:
            GoogleFonts.manrope(fontSize: 11, fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            GoogleFonts.manrope(fontSize: 11, fontWeight: FontWeight.w500),
        items: const [
          BottomNavigationBarItem(
            icon: Padding(
                padding: EdgeInsets.only(bottom: 2),
                child: Icon(Icons.home_rounded)),
            label: 'HOME',
          ),
          BottomNavigationBarItem(
            icon: Padding(
                padding: EdgeInsets.only(bottom: 2),
                child: Icon(Icons.receipt_long_rounded)),
            label: 'ORDERS',
          ),
          BottomNavigationBarItem(
            icon: Padding(
                padding: EdgeInsets.only(bottom: 2),
                child: Icon(Icons.favorite_rounded)),
            label: 'SAVED',
          ),
          BottomNavigationBarItem(
            icon: Padding(
                padding: EdgeInsets.only(bottom: 2),
                child: Icon(Icons.person_outline_rounded)),
            label: 'PROFILE',
          ),
        ],
      ),
    );
  }
}
