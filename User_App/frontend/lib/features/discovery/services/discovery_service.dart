import 'package:user_app/core/api/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/config/app_config.dart';
import '../../../core/api/api_endpoints.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/tenant_site_model.dart';
import '../models/vendor_card_model.dart';
import '../models/vendor_menu_model.dart';
import '../models/promotion_model.dart';
import '../models/search_result_model.dart';
import '../models/user_rating_model.dart';
import '../models/mock_discovery_data.dart';

/// Abstract interface for discovery-related API calls.
abstract class DiscoveryServiceInterface {
  /// EP-96: GET /tenants/:tenantId/sites
  Future<List<TenantSiteModel>> getSites({required String tenantId});

  /// EP-95b: GET /discovery/default-tenant
  Future<String?> getDefaultTenantId();

  /// EP-97: GET /tenants/:id/sites/:siteId/vendors
  Future<List<VendorCardModel>> getVendors({
    required String tenantId,
    required String siteId,
    String? foodType,
    bool? isOpen,
    String? sortBy,
  });

  /// EP-51: GET /discovery/menu?vendor_profile_id=&tenant_id=
  Future<VendorMenuModel> getVendorMenu({
    required String vendorProfileId,
    required String tenantId,
  });

  /// EP-55: GET /discovery/promotions
  Future<List<PromotionModel>> getPromotions({
    required String tenantId,
    required String siteId,
  });

  /// EP-56: POST /discovery/promotions/:id/click
  Future<void> trackPromotionClick({required String promotionId});

  /// POST /discovery/promotions/:id/impression
  Future<void> trackPromotionImpression({required String promotionId});

  /// EP-59: POST /discovery/favourites/vendors — body `vendor_profile_id` (vendor profile UUID).
  Future<void> addFavourite({required String vendorProfileId});

  /// EP-60: DELETE /discovery/favourites/vendors/:vendor_id
  Future<void> removeFavourite({required String vendorProfileId});

  /// EP-58: GET /discovery/favourites/vendors
  Future<List<VendorCardModel>> getFavourites();

  /// EP-52: GET /discovery/search
  Future<SearchResults> search({
    required String query,
    required String tenantId,
    required String siteId,
    String? foodType,
    bool? isOpenOnly,
    String? sortBy,
  });

  /// EP-98: PATCH /auth/profile/default-location
  Future<void> setDefaultLocation({
    required String tenantId,
    required String siteId,
    String? vendorProfileId,
  });

  /// EP-57: GET /discovery/recent-vendors (USER role only; returns empty for guests/errors).
  Future<List<VendorCardModel>> getRecentVendors({
    required String tenantId,
    int limit = 8,
  });

  /// EP-68: POST /orders/:order_id/ratings
  Future<void> submitOrderRating({
    required String orderId,
    required int rating,
    String? review,
  });

  /// EP-69: PUT /orders/:order_id/ratings
  Future<void> updateOrderRating({
    required String orderId,
    required int rating,
    String? review,
  });

  /// EP-70: GET /orders/ratings/me
  Future<List<UserRatingModel>> getMyRatings();
}

/// Mock implementation using static data.
class MockDiscoveryService implements DiscoveryServiceInterface {
  @override
  Future<List<TenantSiteModel>> getSites({required String tenantId}) async {
    await Future.delayed(const Duration(milliseconds: 800));
    return MockDiscoveryData.sites.toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
  }

  @override
  Future<String?> getDefaultTenantId() async {
    await Future.delayed(const Duration(milliseconds: 50));
    return null;
  }

  @override
  Future<List<VendorCardModel>> getVendors({
    required String tenantId,
    required String siteId,
    String? foodType,
    bool? isOpen,
    String? sortBy,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));
    var vendors = MockDiscoveryData.vendors.toList();
    if (isOpen == true) {
      vendors = vendors.where((v) => v.isOpen).toList();
    }
    if (sortBy == 'rating') {
      vendors.sort((a, b) => b.avgRating.compareTo(a.avgRating));
    }
    return vendors;
  }

  @override
  Future<VendorMenuModel> getVendorMenu({
    required String vendorProfileId,
    required String tenantId,
  }) async {
    await Future.delayed(const Duration(milliseconds: 700));
    return MockDiscoveryData.getMenuForVendor(vendorProfileId);
  }

  @override
  Future<List<PromotionModel>> getPromotions({
    required String tenantId,
    required String siteId,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));
    // Banners come from DB (EP-55) only; mock mode does not inject fake promos.
    return [];
  }

  @override
  Future<void> trackPromotionClick({required String promotionId}) async {
    await Future.delayed(const Duration(milliseconds: 200));
  }

  @override
  Future<void> trackPromotionImpression({required String promotionId}) async {
    await Future.delayed(const Duration(milliseconds: 200));
  }

  @override
  Future<void> addFavourite({required String vendorProfileId}) async {
    await Future.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<void> removeFavourite({required String vendorProfileId}) async {
    await Future.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<List<VendorCardModel>> getFavourites() async {
    await Future.delayed(const Duration(milliseconds: 600));
    return MockDiscoveryData.vendors.take(2).toList();
  }

  @override
  Future<void> setDefaultLocation({
    required String tenantId,
    required String siteId,
    String? vendorProfileId,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
  }

  @override
  Future<List<VendorCardModel>> getRecentVendors({
    required String tenantId,
    int limit = 8,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));
    return MockDiscoveryData.vendors.take(limit).toList();
  }

  @override
  Future<SearchResults> search({
    required String query,
    required String tenantId,
    required String siteId,
    String? foodType,
    bool? isOpenOnly,
    String? sortBy,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final q = query.toLowerCase();
    if (q.isEmpty) return SearchResults();

    var matchedVendors = MockDiscoveryData.vendors
        .where((v) =>
            v.businessName.toLowerCase().contains(q) ||
            (v.cuisine?.toLowerCase().contains(q) ?? false))
        .toList();
    if (isOpenOnly == true) {
      matchedVendors = matchedVendors.where((v) => v.isOpen).toList();
    }

    final matchedItems = <SearchItemResult>[];
    for (final vendor in MockDiscoveryData.vendors) {
      final menu = MockDiscoveryData.getMenuForVendor(vendor.vendorProfileId);
      for (final cat in menu.categories) {
        for (final item in cat.items) {
          if (item.name.toLowerCase().contains(q) ||
              (item.description?.toLowerCase().contains(q) ?? false)) {
            if (foodType == null || item.foodType == foodType) {
              matchedItems.add(SearchItemResult(
                item: item,
                vendorId: vendor.vendorProfileId,
                vendorName: vendor.businessName,
              ));
            }
          }
        }
      }
    }

    return SearchResults(vendors: matchedVendors, items: matchedItems);
  }

  @override
  Future<void> submitOrderRating({
    required String orderId,
    required int rating,
    String? review,
  }) async {
    await Future.delayed(const Duration(milliseconds: 350));
  }

  @override
  Future<void> updateOrderRating({
    required String orderId,
    required int rating,
    String? review,
  }) async {
    await Future.delayed(const Duration(milliseconds: 350));
  }

  @override
  Future<List<UserRatingModel>> getMyRatings() async {
    await Future.delayed(const Duration(milliseconds: 400));
    return const [];
  }
}

dynamic _unwrapData(dynamic body) {
  if (body is Map && body['data'] != null) return body['data'];
  return body;
}

/// Real implementation using Dio API client.
class RealDiscoveryService implements DiscoveryServiceInterface {
  final ApiClient _apiClient;
  RealDiscoveryService(this._apiClient);

  @override
  Future<List<TenantSiteModel>> getSites({required String tenantId}) async {
    final response =
        await _apiClient.dio.get(ApiEndpoints.tenantSites(tenantId));
    final data = _unwrapData(response.data);
    List<dynamic> sitesJson;
    if (data is List) {
      sitesJson = data;
    } else if (data is Map<String, dynamic> && data['data'] is List) {
      sitesJson = data['data'] as List<dynamic>;
    } else {
      sitesJson = const [];
    }
    return sitesJson
        .map((json) => TenantSiteModel.fromJson(
              json as Map<String, dynamic>,
              tenantIdFallback: tenantId,
            ))
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
  }

  @override
  Future<String?> getDefaultTenantId() async {
    final response =
        await _apiClient.dio.get(ApiEndpoints.discoveryDefaultTenant);
    final data = _unwrapData(response.data);
    if (data is Map<String, dynamic>) {
      final id = data['default_tenant_id'];
      if (id is String && id.isNotEmpty) return id;
    }
    return null;
  }

  @override
  Future<List<VendorCardModel>> getVendors({
    required String tenantId,
    required String siteId,
    String? foodType,
    bool? isOpen,
    String? sortBy,
  }) async {
    final queryParams = <String, dynamic>{};
    if (foodType != null) queryParams['food_type'] = foodType;
    if (isOpen != null) queryParams['is_open'] = isOpen;
    if (sortBy != null) queryParams['sort_by'] = sortBy;
    final response = await _apiClient.dio.get(
      ApiEndpoints.siteVendors(tenantId, siteId),
      queryParameters: queryParams,
    );
    final data = _unwrapData(response.data);
    List<dynamic> vendorsJson;
    if (data is Map<String, dynamic>) {
      if (data['vendors'] is List) {
        vendorsJson = data['vendors'] as List<dynamic>;
      } else if (data['data'] is Map && data['data']['vendors'] is List) {
        vendorsJson = data['data']['vendors'] as List<dynamic>;
      } else {
        vendorsJson = [];
      }
    } else {
      vendorsJson = [];
    }
    return vendorsJson
        .map((json) => VendorCardModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<VendorMenuModel> getVendorMenu({
    required String vendorProfileId,
    required String tenantId,
  }) async {
    final response = await _apiClient.dio.get(
      ApiEndpoints.vendorMenu,
      queryParameters: {
        'vendor_profile_id': vendorProfileId,
        'tenant_id': tenantId,
      },
    );
    final raw = _unwrapData(response.data);
    if (raw is Map<String, dynamic> && raw.containsKey('categories')) {
      return VendorMenuModel.fromDiscoveryMenuList(raw, vendorProfileId);
    }
    if (raw is Map<String, dynamic>) {
      return VendorMenuModel.fromJson(raw);
    }
    if (raw is List) {
      return VendorMenuModel.fromDiscoveryMenuList(
        {'categories': raw},
        vendorProfileId,
      );
    }
    return VendorMenuModel(
      vendorId: vendorProfileId,
      businessName: 'Menu',
      categories: const [],
    );
  }

  @override
  Future<List<PromotionModel>> getPromotions({
    required String tenantId,
    required String siteId,
  }) async {
    final response = await _apiClient.dio.get(
      ApiEndpoints.promotions,
      queryParameters: {'tenant_id': tenantId, 'site_id': siteId},
    );
    final data = _unwrapData(response.data);
    final List<dynamic> list;
    if (data is List) {
      list = data;
    } else if (data is Map<String, dynamic> && data['data'] is List) {
      list = data['data'] as List<dynamic>;
    } else {
      list = [];
    }
    return list
        .map((json) => PromotionModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> trackPromotionClick({required String promotionId}) async {
    await _apiClient.dio.post(ApiEndpoints.promotionClick(promotionId));
  }

  @override
  Future<void> trackPromotionImpression({required String promotionId}) async {
    await _apiClient.dio.post(ApiEndpoints.promotionImpression(promotionId));
  }

  @override
  Future<void> addFavourite({required String vendorProfileId}) async {
    await _apiClient.dio.post(
      ApiEndpoints.favouriteVendors,
      data: {'vendor_profile_id': vendorProfileId},
    );
  }

  @override
  Future<void> removeFavourite({required String vendorProfileId}) async {
    await _apiClient.dio.delete(
      '${ApiEndpoints.favouriteVendors}/$vendorProfileId',
    );
  }

  @override
  Future<List<VendorCardModel>> getFavourites() async {
    final response = await _apiClient.dio.get(ApiEndpoints.favouriteVendors);
    final data = _unwrapData(response.data);
    final list = data is List ? data : <dynamic>[];
    return list.map((row) {
      final m = row as Map<String, dynamic>;
      return VendorCardModel.fromJson(m)..isFavourited = true;
    }).toList();
  }

  @override
  Future<void> setDefaultLocation({
    required String tenantId,
    required String siteId,
    String? vendorProfileId,
  }) async {
    final body = <String, dynamic>{
      'tenant_id': tenantId,
      'site_id': siteId,
    };
    if (vendorProfileId != null && vendorProfileId.isNotEmpty) {
      body['vendor_profile_id'] = vendorProfileId;
    }
    await _apiClient.dio.patch(ApiEndpoints.defaultLocation, data: body);
  }

  @override
  Future<List<VendorCardModel>> getRecentVendors({
    required String tenantId,
    int limit = 8,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        ApiEndpoints.discoveryRecentVendors,
        queryParameters: {'tenant_id': tenantId, 'limit': limit},
      );
      final data = _unwrapData(response.data);
      final list = data is List ? data : <dynamic>[];
      return list.map((row) => VendorCardModel.fromJson(row as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<SearchResults> search({
    required String query,
    required String tenantId,
    required String siteId,
    String? foodType,
    bool? isOpenOnly,
    String? sortBy,
  }) async {
    final queryParams = <String, dynamic>{
      'q': query,
      'tenant_id': tenantId,
      'site_id': siteId,
    };
    if (foodType == 'VEG') queryParams['veg_only'] = true;
    if (isOpenOnly == true) queryParams['is_open'] = true;
    if (sortBy != null) queryParams['sort_by'] = sortBy;

    final response = await _apiClient.dio.get(
      ApiEndpoints.discoverySearch,
      queryParameters: queryParams,
    );
    final data = _unwrapData(response.data);
    if (data is! Map<String, dynamic>) {
      return SearchResults();
    }
    final vendorsJson = data['vendors'] as List<dynamic>? ?? [];
    final itemsJson = data['items'] as List<dynamic>? ?? [];

    var vendors = vendorsJson
        .map((j) => VendorCardModel.fromJson(j as Map<String, dynamic>))
        .toList();

    final items = <SearchItemResult>[];
    for (final row in itemsJson) {
      final j = row as Map<String, dynamic>;
      final itemMap = Map<String, dynamic>.from(j)
        ..remove('vendor_profile_id')
        ..remove('vendor_name');
      items.add(SearchItemResult(
        item: MenuItemModel.fromJson(itemMap),
        vendorId: j['vendor_profile_id'] as String? ?? '',
        vendorName: j['vendor_name'] as String? ?? '',
      ));
    }

    if (foodType != null && foodType != 'VEG') {
      items.removeWhere((e) => e.item.foodType != foodType);
      final ids =
          items.map((e) => e.vendorId).where((id) => id.isNotEmpty).toSet();
      vendors = vendors.where((v) => ids.contains(v.vendorProfileId)).toList();
    }

    return SearchResults(vendors: vendors, items: items);
  }

  @override
  Future<void> submitOrderRating({
    required String orderId,
    required int rating,
    String? review,
  }) async {
    final body = <String, dynamic>{'rating': rating};
    if (review != null && review.isNotEmpty) body['review'] = review;
    await _apiClient.dio.post(ApiEndpoints.orderRatings(orderId), data: body);
  }

  @override
  Future<void> updateOrderRating({
    required String orderId,
    required int rating,
    String? review,
  }) async {
    final body = <String, dynamic>{'rating': rating};
    if (review != null && review.isNotEmpty) body['review'] = review;
    await _apiClient.dio.put(ApiEndpoints.orderRatings(orderId), data: body);
  }

  @override
  Future<List<UserRatingModel>> getMyRatings() async {
    final response = await _apiClient.dio.get(ApiEndpoints.myOrderRatings);
    final data = _unwrapData(response.data);
    final List<dynamic> list;
    if (data is List) {
      list = data;
    } else if (data is Map<String, dynamic> && data['data'] is List) {
      list = data['data'] as List<dynamic>;
    } else if (data is Map<String, dynamic> && data['items'] is List) {
      list = data['items'] as List<dynamic>;
    } else {
      list = <dynamic>[];
    }
    return list
        .map((j) => UserRatingModel.fromJson(j as Map<String, dynamic>))
        .toList();
  }
}

/// Provider for DiscoveryService — follows [AppConfig.useMockServices] so mock
/// favourites and real DELETE cannot diverge.
final discoveryServiceProvider = Provider<DiscoveryServiceInterface>((ref) {
  if (AppConfig.useMockServices) {
    return MockDiscoveryService();
  }
  final apiClient = ref.watch(apiClientProvider);
  return RealDiscoveryService(apiClient);
});

