import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../../../../features/auth/models/tenant_model.dart';
import '../models/admin_discovery_models.dart';
import 'admin_discovery_service_interface.dart';

/// Admin Discovery (A-13 → A-20) backed by NestJS Module 2 endpoints.
class RealAdminDiscoveryService implements AdminDiscoveryServiceInterface {
  final ApiClient _api;

  RealAdminDiscoveryService(this._api);

  static dynamic _unwrapOuter(dynamic responseData) {
    if (responseData is Map &&
        responseData['success'] == true &&
        responseData.containsKey('data')) {
      return responseData['data'];
    }
    return responseData;
  }

  static List<Map<String, dynamic>> _asJsonList(dynamic inner) {
    if (inner is List) {
      return inner
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    if (inner is Map && inner['data'] is List) {
      return (inner['data'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    return [];
  }

  static Map<String, dynamic>? _asJsonMap(dynamic inner) {
    if (inner is Map<String, dynamic>) return inner;
    if (inner is Map) return Map<String, dynamic>.from(inner);
    return null;
  }

  TenantVendorMapping _mappingFromEp72(String tenantId, Map<String, dynamic> j) {
    return TenantVendorMapping(
      id: j['mapping_id']?.toString() ?? j['id']?.toString() ?? '',
      tenantId: tenantId,
      vendorProfileId:
          j['vendor_id']?.toString() ?? j['vendor_profile_id']?.toString() ?? '',
      siteId: j['site_id'] as String?,
      businessName: j['business_name']?.toString() ?? '',
      logoUrl: j['logo_url'] as String?,
      siteName: j['site_name'] as String?,
      isFeatured: j['is_featured'] as bool? ?? false,
      isVisible: j['is_visible'] as bool? ?? true,
      displayOrder: (j['display_order'] as num?)?.toInt() ?? 0,
      isSuspended: j['is_suspended'] as bool? ?? false,
      isActivePlatform: j['is_active_platform'] as bool? ?? true,
      userId: j['user_id'] as String?,
    );
  }

  Exception _parse(DioException e) {
    final data = e.response?.data;
    String message = e.message ?? 'Something went wrong.';
    if (data is Map<String, dynamic>) {
      final err = data['error'];
      if (err is Map && err['message'] != null) {
        final raw = err['message'];
        message = raw is List ? raw.join('\n') : raw.toString();
      } else if (data['message'] != null) {
        message = data['message'].toString();
      }
    }
    return Exception(message);
  }

  @override
  Future<List<TenantModel>> getTenants() async {
    try {
      final response = await _api.get('/tenants');
      final inner = _unwrapOuter(response.data);
      final list = _asJsonList(inner);
      return list.map((j) => TenantModel.fromJson(j)).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-13: Sites ──────────────────────────────────────────────────

  @override
  Future<List<TenantSite>> getSites(String tenantId) async {
    try {
      final response = await _api.get('/tenants/$tenantId/sites');
      final inner = _unwrapOuter(response.data);
      final list = _asJsonList(inner);
      return list
          .map(
            (j) => TenantSite.fromJson({...j, 'tenant_id': tenantId}),
          )
          .toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<TenantSite> createSite(String tenantId, CreateSiteDto dto) async {
    try {
      final response =
          await _api.post('/admin/tenants/$tenantId/sites', data: dto.toJson());
      final inner = _unwrapOuter(response.data);
      final map = _asJsonMap(inner);
      if (map == null) throw Exception('Invalid site response');
      return TenantSite.fromJson({...map, 'tenant_id': tenantId});
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<TenantSite> updateSite(
    String tenantId,
    String siteId,
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await _api.dio
          .patch('/admin/tenants/$tenantId/sites/$siteId', data: data);
      final inner = _unwrapOuter(response.data);
      final map = _asJsonMap(inner);
      if (map == null) throw Exception('Invalid site response');
      return TenantSite.fromJson({...map, 'tenant_id': tenantId});
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> deactivateSite(String tenantId, String siteId) async {
    try {
      await _api.delete('/admin/tenants/$tenantId/sites/$siteId');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-14: Tenant-Vendor Assignment ────────────────────────────────

  @override
  Future<List<TenantVendorMapping>> getAssignments(String tenantId) async {
    try {
      final response = await _api.get('/admin/tenants/$tenantId/vendors');
      final inner = _unwrapOuter(response.data);
      final list = inner is List
          ? (inner as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : _asJsonList(inner);
      return list.map((j) => _mappingFromEp72(tenantId, j)).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getUnassignedVendors(
    String tenantId,
  ) async {
    try {
      final response = await _api.get('/admin/tenants/$tenantId/vendors/unassigned');
      final inner = _unwrapOuter(response.data);
      final list = inner is List
          ? (inner as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : _asJsonList(inner);
      return list;
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> assignVendor(Map<String, dynamic> data) async {
    try {
      await _api.post('/admin/tenant-vendor-mapping', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> updateAssignment(String id, Map<String, dynamic> data) async {
    try {
      await _api.dio.patch('/admin/tenant-vendor-mapping/$id', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> removeAssignment(String id) async {
    try {
      await _api.delete('/admin/tenant-vendor-mapping/$id');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-15: Discovery Config (EP-36 tenant settings subset) ────────

  @override
  Future<DiscoveryConfig> getDiscoveryConfig(String tenantId) async {
    try {
      final response = await _api.get('/tenants/$tenantId/settings');
      final inner = _unwrapOuter(response.data);
      final map = _asJsonMap(inner);
      if (map == null) {
        throw Exception('Invalid tenant settings response');
      }
      return DiscoveryConfig.fromTenantSettings(map);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> updateDiscoveryConfig(
    String tenantId,
    DiscoveryConfig config,
  ) async {
    try {
      await _api.dio.patch(
        '/admin/tenants/$tenantId/settings',
        data: {
          'is_discovery_enabled': config.discoveryEnabled,
          'subsidy_per_meal': config.subsidyPerMeal,
          'subsidy_type': config.subsidyType,
          'ordering_windows': config.orderingWindows.map((w) => w.toJson()).toList(),
          'allowed_meal_types': config.allowedMealTypes,
        },
      );
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-16: Menu Curation (EP-79 → EP-82) ─────────────────────────

  @override
  Future<List<MenuCurationItem>> getMenuCuration(String tenantId, {String? vendorId}) async {
    try {
      final query = <String, dynamic>{'tenant_id': tenantId};
      if (vendorId != null && vendorId.isNotEmpty) {
        query['vendor_id'] = vendorId;
      }
      final response = await _api.get('/admin/menu-curation', queryParameters: query);
      final inner = _unwrapOuter(response.data);
      final list = _asJsonList(inner);
      return list.map((e) => MenuCurationItem.fromJson(e)).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> setMenuConstraint(Map<String, dynamic> data) async {
    try {
      await _api.post('/admin/menu-curation', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> updateMenuConstraint(String id, Map<String, dynamic> data) async {
    try {
      await _api.dio.patch('/admin/menu-curation/$id', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> removeMenuConstraint(String id) async {
    try {
      await _api.delete('/admin/menu-curation/$id');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-17: Vendor Visibility ───────────────────────────────────────

  @override
  Future<void> toggleVisibility(String mappingId, bool isVisible) async {
    await updateAssignment(mappingId, {'is_visible': isVisible});
  }

  @override
  Future<void> updateVendorProfile(String vendorId, Map<String, dynamic> data) async {
    try {
      await _api.dio.patch('/admin/vendors/$vendorId', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> suspendVendor(String vendorId, String reason) async {
    try {
      await _api.post('/admin/vendors/$vendorId/suspend', data: {'reason': reason});
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> reactivateVendor(String vendorId) async {
    try {
      await _api.post('/admin/vendors/$vendorId/reactivate', data: {'reason': 'Reactivated by admin'});
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-18: Promotions ────────────────────────────────────────────

  @override
  Future<List<AdminPromotion>> getPromotions(String tenantId) async {
    try {
      final response = await _api.get(
        '/admin/discovery/promotions',
        queryParameters: {'tenant_id': tenantId},
      );
      final inner = _unwrapOuter(response.data);
      final list = _asJsonList(inner);
      return list.map((j) => AdminPromotion.fromJson(j)).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> createPromotion(Map<String, dynamic> data) async {
    try {
      await _api.post('/admin/discovery/promotions', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> updatePromotion(String id, Map<String, dynamic> data) async {
    try {
      await _api.dio.patch('/admin/discovery/promotions/$id', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> togglePromotion(String id, bool isActive) async {
    await updatePromotion(id, {'is_active': isActive});
  }

  @override
  Future<void> deletePromotion(String id) async {
    try {
      await _api.delete('/admin/discovery/promotions/$id');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-19: Ratings moderation (flags + moderate only) ─────────────

  @override
  Future<List<AdminReview>> getReviews({String? tenantId, bool? flagged, bool? hidden}) async {
    try {
      if (flagged == true) {
        final response = await _api.get('/admin/discovery/ratings/flags');
        final inner = _unwrapOuter(response.data);
        final list = _asJsonList(inner);
        return list.map(AdminReview.fromFlagRow).toList();
      }
      
      final response = await _api.get(
        '/admin/discovery/ratings',
        queryParameters: {
          if (tenantId != null) 'tenant_id': tenantId,
          if (hidden != null) 'hidden': hidden.toString(),
        },
      );
      final inner = _unwrapOuter(response.data);
      final list = _asJsonList(inner);
      return list.map(AdminReview.fromJson).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> moderateReview(
    String id,
    bool isHidden, {
    String? reason,
  }) async {
    try {
      await _api.dio.patch('/admin/discovery/ratings/$id/moderate', data: {
        'is_hidden': isHidden,
        if (reason != null && reason.isNotEmpty) 'hidden_reason': reason,
      });
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getReviewFlags(String reviewId) async {
    try {
      final response = await _api.get('/admin/discovery/ratings/flags');
      final inner = _unwrapOuter(response.data);
      final list = inner is List
          ? (inner as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : _asJsonList(inner);
      return list
          .where((row) => row['rating_id']?.toString() == reviewId)
          .toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-20: Discovery Analytics ─────────────────────────────────

  @override
  Future<DiscoveryAnalytics> getAnalytics(
    String tenantId, {
    String? from,
    String? to,
  }) async {
    try {
      final params = <String, dynamic>{
        if (tenantId.isNotEmpty) 'tenant_id': tenantId,
        'from': from ?? DateTime.now().subtract(const Duration(days: 7)).toUtc().toIso8601String(),
        'to': to ?? DateTime.now().toUtc().toIso8601String(),
      };
      final response =
          await _api.get('/admin/discovery/analytics', queryParameters: params);
      final inner = _unwrapOuter(response.data);
      final map = _asJsonMap(inner);
      if (map == null) throw Exception('Invalid analytics response');
      return DiscoveryAnalytics.fromBackendMap(map);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<void> exportAnalytics(
    String tenantId, {
    String? from,
    String? to,
  }) async {
    try {
      final params = <String, dynamic>{
        if (tenantId.isNotEmpty) 'tenant_id': tenantId,
        'from': from ?? DateTime.now().subtract(const Duration(days: 7)).toUtc().toIso8601String(),
        'to': to ?? DateTime.now().toUtc().toIso8601String(),
      };
      await _api.dio.get(
        '/admin/discovery/analytics/export',
        queryParameters: params,
        options: Options(responseType: ResponseType.plain),
      );
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getVendorCategories(String vendorId) async {
    try {
      final res = await _api.get('/admin/vendors/$vendorId/categories');
      return _asJsonList(_unwrapOuter(res.data));
    } on DioException catch (e) {
      throw _parse(e);
    }
  }
}

