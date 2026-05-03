import '../../../features/auth/models/tenant_model.dart';
import '../models/admin_discovery_models.dart';
import 'admin_discovery_service_interface.dart';

class MockAdminDiscoveryService implements AdminDiscoveryServiceInterface {
  // In-memory data storage for mock
  final List<TenantSite> _sites = [
    TenantSite(id: 's-1', tenantId: 't-1', name: 'Tower A - 1st Floor', city: 'Bangalore', building: 'Tower A', floor: '1st Floor', vendorCount: 3, isActive: true, displayOrder: 1),
    TenantSite(id: 's-2', tenantId: 't-1', name: 'Tower B - Cafeteria', city: 'Bangalore', building: 'Tower B', floor: 'Ground', vendorCount: 2, isActive: true, displayOrder: 2),
  ];

  final List<TenantVendorMapping> _assignments = [
    TenantVendorMapping(id: 'tv-1', tenantId: 't-1', vendorProfileId: 'v-1', businessName: 'Healthy Bites', siteId: 's-1', siteName: 'Tower A - 1st Floor', isFeatured: true, isVisible: true),
    TenantVendorMapping(id: 'tv-2', tenantId: 't-1', vendorProfileId: 'v-2', businessName: 'Spice Route', siteId: 's-1', siteName: 'Tower A - 1st Floor', isFeatured: false, isVisible: true),
    TenantVendorMapping(id: 'tv-3', tenantId: 't-1', vendorProfileId: 'v-3', businessName: 'Green Bowl', siteId: 's-2', siteName: 'Tower B - Cafeteria', isFeatured: false, isVisible: false),
  ];

  DiscoveryConfig _config = DiscoveryConfig(
    discoveryEnabled: true,
    subsidyType: 'PERCENTAGE',
    orderingWindows: [OrderingWindow(mealType: 'LUNCH', fromTime: '11:00 AM', toTime: '02:30 PM')],
    allowedMealTypes: ['BREAKFAST', 'LUNCH'],
  );

  final List<MenuCurationItem> _menuItems = [
    MenuCurationItem(id: 'mi-1', vendorName: 'Healthy Bites', menuItemId: 'i-1', itemName: 'Quinoa Salad', price: 180, foodType: 'VEG', isVisible: true, forceOos: false),
    MenuCurationItem(id: 'mi-2', vendorName: 'Spice Route', menuItemId: 'i-2', itemName: 'Chicken Tikka', price: 250, foodType: 'NON_VEG', isVisible: true, forceOos: false),
    MenuCurationItem(id: 'mi-3', vendorName: 'Green Bowl', menuItemId: 'i-3', itemName: 'Tofu Wrap', price: 150, foodType: 'VEGAN', isVisible: false, forceOos: true, maxQtyPerItem: 10),
  ];

  final List<TenantModel> _tenants = [
    TenantModel(id: 't-1', name: 'Google Bangalore', hasActiveCafeteria: true),
    TenantModel(id: 't-2', name: 'Microsoft Hyderabad', hasActiveCafeteria: true),
  ];

  final List<AdminPromotion> _promotions = [
    AdminPromotion(id: 'p-1', title: 'Friday Fiesta 20% Off', ctaText: 'Order Now', targetType: 'VENDOR', targetId: 'v-1', bannerImageUrl: 'https://via.placeholder.com/400x120', isActive: true, displayOrder: 1, startAt: DateTime.now().subtract(const Duration(days: 1)), endAt: DateTime.now().add(const Duration(days: 6))),
    AdminPromotion(id: 'p-2', title: 'Free Drink with Meals', ctaText: 'Claim', targetType: 'CATEGORY', isActive: false, displayOrder: 2),
  ];

  final List<AdminReview> _reviews = [
    AdminReview(id: 'r-1', vendorName: 'Healthy Bites', userName: 'Alice S.', rating: 5, reviewText: 'Amazing food, loved it!', isHidden: false, flagCount: 0, createdAt: DateTime.now().subtract(const Duration(days: 1))),
    AdminReview(id: 'r-2', vendorName: 'Spice Route', userName: 'Bob M.', rating: 2, reviewText: 'Too spicy, delivery was late.', isHidden: false, flagCount: 3, createdAt: DateTime.now().subtract(const Duration(days: 2))),
    AdminReview(id: 'r-3', vendorName: 'Green Bowl', userName: 'Charlie', rating: 1, reviewText: 'Inappropriate content.', isHidden: true, hideReason: 'Violates terms', flagCount: 5, createdAt: DateTime.now().subtract(const Duration(days: 5))),
  ];

  Future<void> _delay() => Future.delayed(const Duration(milliseconds: 500));

  @override
  Future<List<TenantModel>> getTenants() async {
    await _delay();
    return _tenants;
  }

  @override
  Future<List<TenantSite>> getSites(String tenantId) async {
    await _delay();
    if (tenantId.isEmpty) return _sites.toList();
    return _sites.where((s) => s.tenantId == tenantId).toList();
  }

  @override
  Future<TenantSite> createSite(String tenantId, CreateSiteDto dto) async {
    await _delay();
    final s = TenantSite(id: 's-${DateTime.now().millisecondsSinceEpoch}', tenantId: tenantId.isEmpty ? 't-1' : tenantId, name: dto.name, city: dto.city, building: dto.building, floor: dto.floor, address: dto.address, vendorCount: 0, isActive: true, displayOrder: dto.displayOrder);
    _sites.add(s);
    return s;
  }

  @override
  Future<TenantSite> updateSite(String tenantId, String siteId, Map<String, dynamic> data) async {
    await _delay();
    final i = _sites.indexWhere((s) => s.id == siteId);
    if (i == -1) throw Exception('Not found');
    final s = _sites[i];
    final updated = TenantSite(id: s.id, tenantId: s.tenantId, name: data['name'] ?? s.name, city: data['city'] ?? s.city, building: data['building'] ?? s.building, floor: data['floor'] ?? s.floor, address: data['address'] ?? s.address, vendorCount: s.vendorCount, isActive: s.isActive, displayOrder: data['display_order'] ?? s.displayOrder);
    _sites[i] = updated;
    return updated;
  }

  @override
  Future<void> deactivateSite(String tenantId, String siteId) async {
    await _delay();
    final i = _sites.indexWhere((s) => s.id == siteId);
    if (i != -1) _sites[i] = TenantSite(id: _sites[i].id, tenantId: _sites[i].tenantId, name: _sites[i].name, city: _sites[i].city, building: _sites[i].building, floor: _sites[i].floor, address: _sites[i].address, vendorCount: _sites[i].vendorCount, isActive: false, displayOrder: _sites[i].displayOrder);
  }

  @override
  Future<List<TenantVendorMapping>> getAssignments(String tenantId) async {
    await _delay();
    if (tenantId.isEmpty) return _assignments.toList();
    return _assignments.where((a) => a.tenantId == tenantId).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getUnassignedVendors(String tenantId) async {
    await _delay();
    return [
      {'vendor_id': 'v-un-1', 'business_name': 'Mock Unassigned A'},
      {'vendor_id': 'v-un-2', 'business_name': 'Mock Unassigned B'},
    ];
  }

  @override
  Future<void> assignVendor(Map<String, dynamic> data) async {
    await _delay();
    final siteId = data['site_id'] as String?;
    final siteName = siteId != null
        ? _sites
            .firstWhere((s) => s.id == siteId, orElse: () => _sites.first)
            .name
        : null;
    _assignments.add(TenantVendorMapping(
      id: 'tv-${DateTime.now().millisecondsSinceEpoch}',
      tenantId: data['tenant_id']?.toString() ?? 't-1',
      vendorProfileId: data['vendor_profile_id']?.toString() ?? 'v-temp',
      businessName: data['business_name']?.toString() ??
          data['vendor_name']?.toString() ??
          'New Vendor',
      siteId: siteId,
      siteName: siteName,
      isFeatured: false,
      isVisible: true,
    ));
  }

  @override
  Future<void> updateAssignment(String id, Map<String, dynamic> data) async {
    await _delay();
    final i = _assignments.indexWhere((a) => a.id == id);
    if (i != -1) {
      bool isF = data['is_featured'] ?? _assignments[i].isFeatured;
      bool isV = data['is_visible'] ?? _assignments[i].isVisible;
      _assignments[i] = TenantVendorMapping(id: _assignments[i].id, tenantId: _assignments[i].tenantId, vendorProfileId: _assignments[i].vendorProfileId, businessName: _assignments[i].businessName, siteId: _assignments[i].siteId, siteName: _assignments[i].siteName, logoUrl: _assignments[i].logoUrl, isFeatured: isF, isVisible: isV);
    }
  }

  @override
  Future<void> removeAssignment(String id) async {
    await _delay();
    _assignments.removeWhere((a) => a.id == id);
  }

  @override
  Future<DiscoveryConfig> getDiscoveryConfig(String tenantId) async {
    await _delay();
    return _config;
  }

  @override
  Future<void> updateDiscoveryConfig(String tenantId, DiscoveryConfig config) async {
    await _delay();
    _config = config;
  }

  @override
  Future<List<MenuCurationItem>> getMenuCuration(String tenantId, {String? vendorId}) async {
    await _delay();
    if (vendorId != null) {
      return _menuItems.where((m) => m.vendorName.contains(vendorId)).toList(); // simple mock filtering
    }
    return _menuItems;
  }

  @override
  Future<void> setMenuConstraint(Map<String, dynamic> data) async {
    await _delay();
  }

  @override
  Future<void> updateMenuConstraint(String id, Map<String, dynamic> data) async {
    await _delay();
    final i = _menuItems.indexWhere((m) => m.id == id);
    if (i != -1) {
      final old = _menuItems[i];
      _menuItems[i] = MenuCurationItem(
          id: old.id,
          vendorName: old.vendorName,
          menuItemId: old.menuItemId,
          itemName: old.itemName,
          price: old.price,
          foodType: old.foodType,
          isVisible: data['is_visible'] ?? old.isVisible,
          forceOos: data['force_oos'] ?? old.forceOos,
          maxQtyPerItem: data.containsKey('max_qty_per_item')
              ? data['max_qty_per_item']
              : data.containsKey('max_qty')
                  ? data['max_qty']
                  : old.maxQtyPerItem);
    }
  }

  @override
  Future<void> removeMenuConstraint(String id) async {
    await _delay();
  }

  @override
  Future<void> toggleVisibility(String mappingId, bool isVisible) async {
    await _delay();
    await updateAssignment(mappingId, {'is_visible': isVisible});
  }

  @override
  Future<void> updateVendorProfile(String vendorId, Map<String, dynamic> data) async {
    await _delay();
  }

  @override
  Future<void> suspendVendor(String vendorId, String reason) async {
    await _delay();
  }

  @override
  Future<void> reactivateVendor(String vendorId) async {
    await _delay();
  }

  @override
  Future<List<AdminPromotion>> getPromotions(String tenantId) async {
    await _delay();
    return _promotions;
  }

  @override
  Future<void> createPromotion(Map<String, dynamic> data) async {
    await _delay();
    _promotions.add(AdminPromotion(id: 'p-${DateTime.now().millisecondsSinceEpoch}', title: data['title'] ?? '', ctaText: data['cta_text'], targetType: data['target_type'] ?? 'VENDOR', isActive: data['is_active'] ?? true, displayOrder: data['display_order'] ?? 0));
  }

  @override
  Future<void> updatePromotion(String id, Map<String, dynamic> data) async {
    await _delay();
    final i = _promotions.indexWhere((p) => p.id == id);
    if (i != -1) {
      final old = _promotions[i];
      _promotions[i] = AdminPromotion(id: old.id, title: data['title'] ?? old.title, bannerImageUrl: data['banner_image_url'] ?? old.bannerImageUrl, ctaText: data['cta_text'] ?? old.ctaText, targetType: data['target_type'] ?? old.targetType, targetId: old.targetId, isActive: data['is_active'] ?? old.isActive, displayOrder: data['display_order'] ?? old.displayOrder, startAt: old.startAt, endAt: old.endAt);
    }
  }

  @override
  Future<void> togglePromotion(String id, bool isActive) async {
    await updatePromotion(id, {'is_active': isActive});
  }

  @override
  Future<void> deletePromotion(String id) async {
    await _delay();
    _promotions.removeWhere((p) => p.id == id);
  }

  @override
  Future<List<AdminReview>> getReviews({String? tenantId, bool? flagged, bool? hidden}) async {
    await _delay();
    var res = _reviews.toList();
    if (flagged == true) res = res.where((r) => r.flagCount > 0).toList();
    if (hidden == true) res = res.where((r) => r.isHidden).toList();
    return res;
  }

  @override
  Future<void> moderateReview(String id, bool isHidden, {String? reason}) async {
    await _delay();
    final i = _reviews.indexWhere((r) => r.id == id);
    if (i != -1) {
      final old = _reviews[i];
      _reviews[i] = AdminReview(id: old.id, vendorName: old.vendorName, userName: old.userName, rating: old.rating, reviewText: old.reviewText, isHidden: isHidden, hideReason: isHidden ? reason : null, flagCount: old.flagCount, createdAt: old.createdAt);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getReviewFlags(String reviewId) async {
    await _delay();
    return [{'reason': 'Spam', 'created_at': DateTime.now().toIso8601String()}];
  }

  @override
  Future<DiscoveryAnalytics> getAnalytics(String tenantId, {String? from, String? to}) async {
    await _delay();
    return DiscoveryAnalytics(
      totalFavourites: 1540,
      promotionClicks: 320,
      avgRating: 4.2,
      topSearchTerm: 'Biryani',
      vendorPopularity: [
        VendorPopularity(vendorName: 'Healthy Bites', favouriteCount: 850),
        VendorPopularity(vendorName: 'Spice Route', favouriteCount: 420),
        VendorPopularity(vendorName: 'Green Bowl', favouriteCount: 270),
      ],
      ratingDistribution: {5: 45, 4: 30, 3: 15, 2: 5, 1: 5},
      dailyClicks: [
        DailyClicks(date: '2026-04-26', clicks: 40),
        DailyClicks(date: '2026-04-27', clicks: 55),
        DailyClicks(date: '2026-04-28', clicks: 30),
        DailyClicks(date: '2026-04-29', clicks: 65),
        DailyClicks(date: '2026-04-30', clicks: 45),
        DailyClicks(date: '2026-05-01', clicks: 85),
      ],
    );
  }

  @override
  Future<void> exportAnalytics(String tenantId, {String? from, String? to}) async {
    await _delay();
  }

  @override
  Future<List<Map<String, dynamic>>> getVendorCategories(String vendorId) async {
    await _delay();
    return [
      {'id': 'cat-1', 'name': 'Mock Category 1'},
      {'id': 'cat-2', 'name': 'Mock Category 2'},
    ];
  }
}
