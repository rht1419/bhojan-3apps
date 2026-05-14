import 'package:user_app/core/utils/storage_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../cart/providers/cart_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/vendor_card_model.dart';
import '../models/search_result_model.dart';
import '../models/filter_state.dart';
import '../providers/location_provider.dart';
import '../utils/discovery_context.dart';
import '../services/discovery_service.dart';
import '../widgets/discovery_remote_image.dart';
import '../widgets/filter_bottom_sheet.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _debounce;
  SearchResults? _results;
  bool _isLoading = false;
  bool _hasSearched = false;
  List<String> _recentSearches = [];
  String? _foodTypeFilter;
  FilterState _advancedFilters = FilterState.empty;

  static const _recentKey = 'recent_searches';

  @override
  void initState() {
    super.initState();
    _loadRecent();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    final storage = ref.read(storageServiceProvider);
    final stored = await storage.read(_recentKey);
    if (stored != null && mounted) {
      setState(() => _recentSearches =
          stored.split('||').where((s) => s.isNotEmpty).take(5).toList());
    }
  }

  Future<void> _saveRecent(String query) async {
    if (query.trim().isEmpty) return;
    _recentSearches.remove(query);
    _recentSearches.insert(0, query);
    if (_recentSearches.length > 5) {
      _recentSearches = _recentSearches.sublist(0, 5);
    }
    final storage = ref.read(storageServiceProvider);
    await storage.write(_recentKey, _recentSearches.join('||'));
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(query));
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _results = null;
        _hasSearched = false;
      });
      return;
    }
    setState(() => _isLoading = true);
    try {
      final service = ref.read(discoveryServiceProvider);
      final user = ref.read(authNotifierProvider).user;
      final loc = ref.read(locationNotifierProvider).savedLocation;
      final tenantId = discoveryTenantId(user, loc);
      final siteId = discoverySiteId(user, loc);
      if (tenantId.isEmpty || siteId.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Choose an office location first (tap the header).'),
            ),
          );
          setState(() => _isLoading = false);
        }
        return;
      }
      final results = await service.search(
        query: query,
        tenantId: tenantId,
        siteId: siteId,
        foodType: _foodTypeFilter,
        isOpenOnly: _advancedFilters.isOpenOnly ? true : null,
        sortBy: _advancedFilters.sortBy,
      );
      _saveRecent(query);
      if (mounted) {
        setState(() {
          _results = results;
          _isLoading = false;
          _hasSearched = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Search failed. Try again.')),
        );
      }
    }
  }

  void _onRecentTap(String query) {
    _controller.text = query;
    _search(query);
  }

  void _setFilter(String? type) {
    setState(() => _foodTypeFilter = _foodTypeFilter == type ? null : type);
    if (_controller.text.isNotEmpty) _search(_controller.text);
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

  Future<void> _addSearchItemToCart(SearchItemResult result) async {
    final item = result.item;
    if (!item.isAvailable) return;

    final user = ref.read(authNotifierProvider).user;
    final loc = ref.read(locationNotifierProvider).savedLocation;
    final tenantId = discoveryTenantId(user, loc);
    if (tenantId.isEmpty || result.vendorId.isEmpty || item.id.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to add item. Please retry.')),
      );
      return;
    }

    final existingCart = ref.read(cartProvider).value;
    if (existingCart != null &&
        existingCart.items.isNotEmpty &&
        existingCart.vendorId != result.vendorId) {
      final shouldReplace = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Replace existing cart?'),
              content: Text(
                'Your cart has items from ${existingCart.vendorName}. '
                'Do you want to clear it and add this item instead?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Replace cart'),
                ),
              ],
            ),
          ) ??
          false;
      if (!shouldReplace) return;
      await ref.read(cartProvider.notifier).clearCart();
    }

    final error = await ref.read(cartProvider.notifier).addItem(
          vendorId: result.vendorId,
          tenantId: tenantId,
          menuItemId: item.id,
          quantity: 1,
        );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? '${item.name} added to cart'),
        backgroundColor: error == null ? AppColors.success : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      body: SafeArea(
        child: Column(children: [
          _buildSearchBar(),
          _buildFilterRow(),
          Expanded(
            child: _isLoading
                ? _buildShimmer()
                : _hasSearched
                    ? _buildResults()
                    : _buildRecentSearches(),
          ),
        ]),
      ),
    );
  }

  // ── Search Bar ────────────────────────────────────────────────────

  Widget _buildSearchBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.neutral,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(children: [
              Icon(Icons.search_rounded, color: Colors.grey.shade400, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  onChanged: _onQueryChanged,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14, color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search food, vendors...',
                    hintStyle: GoogleFonts.plusJakartaSans(
                        fontSize: 14, color: Colors.grey.shade400),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              if (_controller.text.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    _controller.clear();
                    setState(() {
                      _results = null;
                      _hasSearched = false;
                    });
                  },
                  child: Icon(Icons.close_rounded,
                      size: 18, color: Colors.grey.shade500),
                ),
            ]),
          ),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: () => context.pop(),
          child: Text('Cancel',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary)),
        ),
      ]),
    );
  }

  // ── Filter Row ────────────────────────────────────────────────────

  Widget _buildFilterRow() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            _filterChip('Filters ▼', null, isMain: true),
            _filterChip('Vegan', 'VEGAN'),
            _filterChip('Veg', 'VEG'),
            _filterChip('Non-Veg', 'NON_VEG'),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, String? type, {bool isMain = false}) {
    final isActive = isMain
        ? (_foodTypeFilter != null || _advancedFilters.hasActiveFilters)
        : _foodTypeFilter == type;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: isMain
            ? () async {
                final result = await showFilterBottomSheet(
                  context,
                  initial: FilterState(
                    foodType: _foodTypeFilter,
                    isOpenOnly: _advancedFilters.isOpenOnly,
                    sortBy: _advancedFilters.sortBy,
                  ),
                );
                if (result != null) {
                  setState(() {
                    _advancedFilters = result;
                    _foodTypeFilter = result.foodType;
                  });
                  if (_controller.text.isNotEmpty) _search(_controller.text);
                }
              }
            : () => _setFilter(type),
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
                    : (isActive ? AppColors.primary : Colors.grey.shade300)),
          ),
          child: Text(label,
              style: GoogleFonts.manrope(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isMain || isActive
                      ? Colors.white
                      : Colors.grey.shade700)),
        ),
      ),
    );
  }

  // ── Recent Searches ───────────────────────────────────────────────

  Widget _buildRecentSearches() {
    if (_recentSearches.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.search_rounded, size: 56, color: Colors.grey.shade300),
          const SizedBox(height: 8),
          Text('Search for food or vendors',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: Colors.grey.shade400)),
        ]),
      );
    }
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: [
        Text('Recent Searches',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500)),
        const SizedBox(height: 8),
        ..._recentSearches.map((q) => ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(Icons.history_rounded,
                  color: Colors.grey.shade400, size: 20),
              title: Text(q,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 14, color: AppColors.textPrimary)),
              trailing: Icon(Icons.north_west_rounded,
                  color: Colors.grey.shade300, size: 16),
              onTap: () => _onRecentTap(q),
            )),
      ],
    );
  }

  // ── Loading Shimmer ───────────────────────────────────────────────

  Widget _buildShimmer() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: List.generate(
          3,
          (_) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(children: [
                  _shimmer(50, 50, 12),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        _shimmer(160, 16, 6),
                        const SizedBox(height: 6),
                        _shimmer(100, 12, 6),
                      ])),
                  _shimmer(60, 60, 12),
                ]),
              )),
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

  // ── Results ───────────────────────────────────────────────────────

  Widget _buildResults() {
    final r = _results;
    if (r == null || r.isEmpty) return _buildEmpty();

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: [
        // Vendors section
        if (r.vendors.isNotEmpty) ...[
          Row(children: [
            Text('Vendors',
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade500)),
            const Spacer(),
            Text('See All',
                style: GoogleFonts.manrope(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary)),
          ]),
          const SizedBox(height: 8),
          ...r.vendors.map((v) => _buildVendorRow(v)),
          const SizedBox(height: 16),
        ],
        // Items section
        if (r.items.isNotEmpty) ...[
          Text('Items',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade500)),
          const SizedBox(height: 8),
          ...r.items.map((item) => _buildItemRow(item)),
        ],
      ],
    );
  }

  Widget _buildVendorRow(VendorCardModel vendor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => context.push(
            '/vendor-menu/${vendor.vendorProfileId}',
            extra: {'vendorName': vendor.businessName},
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              // Logo
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: (vendor.logoUrl ?? vendor.bannerUrl) != null
                      ? discoveryRemoteOrAssetImage(
                          vendor.logoUrl ?? vendor.bannerUrl,
                          fit: BoxFit.cover,
                          error: (_, __, ___) => _vendorLogoFallback(vendor),
                        )
                      : _vendorLogoFallback(vendor),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(vendor.businessName,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary)),
                      if (vendor.cuisine != null)
                        Text(vendor.cuisine!,
                            style: GoogleFonts.manrope(
                                fontSize: 12, color: Colors.grey.shade500)),
                    ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.star_rounded,
                      size: 14, color: Colors.amber.shade700),
                  const SizedBox(width: 2),
                  Text(vendor.avgRating.toStringAsFixed(1),
                      style: GoogleFonts.manrope(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: vendor.isOpen
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(vendor.isOpen ? 'OPEN' : 'CLOSED',
                      style: GoogleFonts.manrope(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: vendor.isOpen
                              ? AppColors.primary
                              : Colors.red.shade600,
                          letterSpacing: 0.5)),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _vendorLogoFallback(VendorCardModel vendor) {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.08),
      child: Center(
        child: Text(
          vendor.businessName.isNotEmpty ? vendor.businessName[0] : '?',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  Widget _buildItemRow(SearchItemResult result) {
    final item = result.item;
    final isOOS = !item.isAvailable;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Opacity(
        opacity: isOOS ? 0.55 : 1.0,
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => context.push(
              '/vendor-menu/${result.vendorId}',
              extra: {'vendorName': result.vendorName},
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                // Food type dot + info
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                                border: Border.all(
                                    color: _foodTypeColor(item.foodType),
                                    width: 1.5),
                                borderRadius: BorderRadius.circular(3)),
                            child: Center(
                                child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                        color: _foodTypeColor(item.foodType),
                                        shape: BoxShape.circle))),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(item.name,
                                  style: GoogleFonts.plusJakartaSans(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis)),
                        ]),
                        const SizedBox(height: 3),
                        Text('at ${result.vendorName}',
                            style: GoogleFonts.manrope(
                                fontSize: 12, color: Colors.grey.shade500)),
                        const SizedBox(height: 4),
                        Row(children: [
                          Text(
                              '₹${item.basePrice.toStringAsFixed(item.basePrice.truncateToDouble() == item.basePrice ? 0 : 2)}',
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  decoration: isOOS
                                      ? TextDecoration.lineThrough
                                      : null)),
                          if (isOOS) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                  color: Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(4)),
                              child: Text('OUT OF STOCK',
                                  style: GoogleFonts.manrope(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.grey.shade600,
                                      letterSpacing: 0.3)),
                            ),
                          ],
                        ]),
                      ]),
                ),
                const SizedBox(width: 8),
                // Image + Add
                Stack(alignment: Alignment.bottomRight, children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 60,
                      height: 60,
                      child: item.imageUrl != null
                          ? discoveryRemoteOrAssetImage(
                              item.imageUrl,
                              fit: BoxFit.cover,
                              placeholder: Container(
                                  color: Colors.grey.shade100,
                                  child: Icon(Icons.restaurant,
                                      size: 24, color: Colors.grey.shade300)),
                              error: (_, __, ___) => Container(
                                  color: Colors.grey.shade100,
                                  child: Icon(Icons.restaurant,
                                      size: 24, color: Colors.grey.shade300)),
                            )
                          : Container(
                              color: Colors.grey.shade100,
                              child: Icon(Icons.restaurant,
                                  size: 24, color: Colors.grey.shade300)),
                    ),
                  ),
                  if (!isOOS)
                    Positioned(
                      bottom: -2,
                      right: -2,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _addSearchItemToCart(result),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.primary)),
                          child: Text('ADD',
                              style: GoogleFonts.manrope(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary)),
                        ),
                      ),
                    ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ── Empty State ───────────────────────────────────────────────────

  Widget _buildEmpty() {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.search_off_rounded, size: 56, color: Colors.grey.shade300),
        const SizedBox(height: 12),
        Text("Nothing found for '${_controller.text}'",
            style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500)),
        const SizedBox(height: 4),
        Text('Try a different search',
            style: AppTextStyles.bodyMedium
                .copyWith(color: Colors.grey.shade400, fontSize: 13)),
      ]),
    );
  }
}

