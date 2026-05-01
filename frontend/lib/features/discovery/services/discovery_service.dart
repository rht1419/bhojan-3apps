import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/tenant_site_model.dart';
import '../models/vendor_card_model.dart';
import '../models/vendor_menu_model.dart';
import '../models/promotion_model.dart';
import '../models/search_result_model.dart';
import '../models/mock_discovery_data.dart';

/// Abstract interface for discovery-related API calls.
abstract class DiscoveryServiceInterface {
  /// EP-96: GET /tenants/:tenantId/sites
  Future<List<TenantSiteModel>> getSites({required String tenantId});

  /// EP-97: GET /tenants/:id/sites/:siteId/vendors
  Future<List<VendorCardModel>> getVendors({
    required String tenantId,
    required String siteId,
    String? foodType,
    bool? isOpen,
    String? sortBy,
  });

  /// EP-53: GET /discovery/menu
  Future<VendorMenuModel> getVendorMenu({
    required String vendorId,
    required String tenantId,
  });

  /// EP-55: GET /discovery/promotions
  Future<List<PromotionModel>> getPromotions({
    required String tenantId,
    required String siteId,
  });

  /// EP-56: POST /discovery/promotions/:id/click
  Future<void> trackPromotionClick({required String promotionId});

  /// EP-58: POST /discovery/favourites/vendors
  Future<void> addFavourite({required String vendorId});

  /// EP-60: DELETE /discovery/favourites/vendors/:id
  Future<void> removeFavourite({required String vendorId});

  /// EP-59: GET /discovery/favourites/vendors
  Future<List<VendorCardModel>> getFavourites();

  /// EP-54: GET /discovery/search
  Future<SearchResults> search({
    required String query,
    required String tenantId,
    required String siteId,
    String? foodType,
    String? sortBy,
  });

  /// EP-98: PATCH /auth/profile/default-location
  Future<void> setDefaultLocation({required String siteId});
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
    required String vendorId,
    required String tenantId,
  }) async {
    await Future.delayed(const Duration(milliseconds: 700));
    return MockDiscoveryData.getMenuForVendor(vendorId);
  }

  @override
  Future<List<PromotionModel>> getPromotions({
    required String tenantId,
    required String siteId,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));
    return MockDiscoveryData.promotions.toList();
  }

  @override
  Future<void> trackPromotionClick({required String promotionId}) async {
    await Future.delayed(const Duration(milliseconds: 200));
  }

  @override
  Future<void> addFavourite({required String vendorId}) async {
    await Future.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<void> removeFavourite({required String vendorId}) async {
    await Future.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<List<VendorCardModel>> getFavourites() async {
    await Future.delayed(const Duration(milliseconds: 600));
    // Return first 2 vendors as mock favourites
    return MockDiscoveryData.vendors.take(2).toList();
  }

  @override
  Future<void> setDefaultLocation({required String siteId}) async {
    await Future.delayed(const Duration(milliseconds: 500));
  }

  @override
  Future<SearchResults> search({
    required String query,
    required String tenantId,
    required String siteId,
    String? foodType,
    String? sortBy,
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final q = query.toLowerCase();
    if (q.isEmpty) return SearchResults();

    // Search vendors
    final matchedVendors = MockDiscoveryData.vendors
        .where((v) => v.businessName.toLowerCase().contains(q) || (v.cuisine?.toLowerCase().contains(q) ?? false))
        .toList();

    // Search menu items across all vendors
    final matchedItems = <SearchItemResult>[];
    for (final vendor in MockDiscoveryData.vendors) {
      final menu = MockDiscoveryData.getMenuForVendor(vendor.vendorProfileId);
      for (final cat in menu.categories) {
        for (final item in cat.items) {
          if (item.name.toLowerCase().contains(q) || (item.description?.toLowerCase().contains(q) ?? false)) {
            if (foodType == null || item.foodType == foodType) {
              matchedItems.add(SearchItemResult(item: item, vendorId: vendor.vendorProfileId, vendorName: vendor.businessName));
            }
          }
        }
      }
    }

    return SearchResults(vendors: matchedVendors, items: matchedItems);
  }
}

/// Real implementation using Dio API client.
class RealDiscoveryService implements DiscoveryServiceInterface {
  final ApiClient _apiClient;
  RealDiscoveryService(this._apiClient);

  @override
  Future<List<TenantSiteModel>> getSites({required String tenantId}) async {
    final response = await _apiClient.dio.get(ApiEndpoints.tenantSites(tenantId));
    final data = response.data['data'] as Map<String, dynamic>;
    final sitesJson = data['sites'] as List<dynamic>;
    return sitesJson.map((json) => TenantSiteModel.fromJson(json as Map<String, dynamic>)).toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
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
    final data = response.data['data'] as Map<String, dynamic>;
    final vendorsJson = data['vendors'] as List<dynamic>;
    return vendorsJson.map((json) => VendorCardModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  @override
  Future<VendorMenuModel> getVendorMenu({
    required String vendorId,
    required String tenantId,
  }) async {
    final response = await _apiClient.dio.get(
      ApiEndpoints.vendorMenu,
      queryParameters: {'vendor_id': vendorId, 'tenant_id': tenantId},
    );
    return VendorMenuModel.fromJson(response.data['data'] as Map<String, dynamic>);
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
    final data = response.data['data'] as Map<String, dynamic>;
    final promosJson = data['promotions'] as List<dynamic>;
    return promosJson.map((json) => PromotionModel.fromJson(json as Map<String, dynamic>)).toList();
  }

  @override
  Future<void> trackPromotionClick({required String promotionId}) async {
    await _apiClient.dio.post(ApiEndpoints.promotionClick(promotionId));
  }

  @override
  Future<void> addFavourite({required String vendorId}) async {
    await _apiClient.dio.post(ApiEndpoints.favouriteVendors, data: {'vendor_id': vendorId});
  }

  @override
  Future<void> removeFavourite({required String vendorId}) async {
    await _apiClient.dio.delete('${ApiEndpoints.favouriteVendors}/$vendorId');
  }

  @override
  Future<List<VendorCardModel>> getFavourites() async {
    final response = await _apiClient.dio.get(ApiEndpoints.favouriteVendors);
    final data = response.data['data'] as Map<String, dynamic>;
    final vendorsJson = data['vendors'] as List<dynamic>;
    return vendorsJson.map((j) => VendorCardModel.fromJson(j as Map<String, dynamic>)).toList();
  }

  @override
  Future<void> setDefaultLocation({required String siteId}) async {
    await _apiClient.dio.patch(ApiEndpoints.defaultLocation, data: {'site_id': siteId});
  }

  @override
  Future<SearchResults> search({
    required String query,
    required String tenantId,
    required String siteId,
    String? foodType,
    String? sortBy,
  }) async {
    final queryParams = <String, dynamic>{'q': query, 'tenant_id': tenantId, 'site_id': siteId};
    if (foodType != null) queryParams['food_type'] = foodType;
    if (sortBy != null) queryParams['sort_by'] = sortBy;
    final response = await _apiClient.dio.get(ApiEndpoints.discoverySearch, queryParameters: queryParams);
    final data = response.data['data'] as Map<String, dynamic>;
    final vendorsJson = data['vendors'] as List<dynamic>? ?? [];
    final itemsJson = data['items'] as List<dynamic>? ?? [];
    return SearchResults(
      vendors: vendorsJson.map((j) => VendorCardModel.fromJson(j as Map<String, dynamic>)).toList(),
      items: itemsJson.map((j) {
        final item = MenuItemModel.fromJson(j['item'] as Map<String, dynamic>);
        return SearchItemResult(item: item, vendorId: j['vendor_id'] as String, vendorName: j['vendor_name'] as String);
      }).toList(),
    );
  }
}

/// Provider for DiscoveryService.
/// TODO: Switch to RealDiscoveryService once backend discovery endpoints are implemented.
final discoveryServiceProvider = Provider<DiscoveryServiceInterface>((ref) {
  return MockDiscoveryService();
});
