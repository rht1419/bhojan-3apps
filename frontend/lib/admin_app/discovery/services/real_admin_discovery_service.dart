import 'package:dio/dio.dart';
import '../../../../core/api/api_client.dart';
import '../models/admin_discovery_models.dart';
import 'admin_discovery_service_interface.dart';

/// Unified service for all Admin Discovery API calls (A-13 → A-20)
class RealAdminDiscoveryService implements AdminDiscoveryServiceInterface {
  final ApiClient _api;

  RealAdminDiscoveryService(this._api);

  // ── A-13: Sites ──────────────────────────────────────────────────

  Future<List<TenantSite>> getSites(String tenantId) async {
    try {
      final response = await _api.get('/tenants/$tenantId/sites');
      final raw = response.data;
      final list = raw is List ? raw : (raw['data'] as List? ?? []);
      return list.map((j) => TenantSite.fromJson(j as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<TenantSite> createSite(String tenantId, CreateSiteDto dto) async {
    try {
      final response = await _api.post('/admin/tenants/$tenantId/sites', data: dto.toJson());
      return TenantSite.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<TenantSite> updateSite(String tenantId, String siteId, Map<String, dynamic> data) async {
    try {
      final response = await _api.dio.patch('/admin/tenants/$tenantId/sites/$siteId', data: data);
      return TenantSite.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> deactivateSite(String tenantId, String siteId) async {
    try {
      await _api.delete('/admin/tenants/$tenantId/sites/$siteId');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-14: Tenant-Vendor Assignment ────────────────────────────────

  Future<List<TenantVendorMapping>> getAssignments(String tenantId) async {
    try {
      final response = await _api.get('/admin/tenant-vendor-mapping', queryParameters: {'tenant_id': tenantId});
      final raw = response.data;
      final list = raw is List ? raw : (raw['data'] as List? ?? []);
      return list.map((j) => TenantVendorMapping.fromJson(j as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> assignVendor(Map<String, dynamic> data) async {
    try {
      await _api.post('/admin/tenant-vendor-mapping', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> updateAssignment(String id, Map<String, dynamic> data) async {
    try {
      await _api.dio.patch('/admin/tenant-vendor-mapping/$id', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> removeAssignment(String id) async {
    try {
      await _api.delete('/admin/tenant-vendor-mapping/$id');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-15: Discovery Config ────────────────────────────────────────

  Future<DiscoveryConfig> getDiscoveryConfig(String tenantId) async {
    try {
      final response = await _api.get('/admin/tenants/$tenantId/discovery-config');
      return DiscoveryConfig.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> updateDiscoveryConfig(String tenantId, DiscoveryConfig config) async {
    try {
      await _api.dio.patch('/admin/tenants/$tenantId/discovery-config', data: config.toJson());
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-16: Menu Curation ──────────────────────────────────────────

  Future<List<MenuCurationItem>> getMenuCuration(String tenantId) async {
    try {
      final response = await _api.get('/admin/menu-curation', queryParameters: {'tenant_id': tenantId});
      final raw = response.data;
      final list = raw is List ? raw : (raw['data'] as List? ?? []);
      return list.map((j) => MenuCurationItem.fromJson(j as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> setMenuConstraint(Map<String, dynamic> data) async {
    try {
      await _api.post('/admin/menu-curation', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> updateMenuConstraint(String id, Map<String, dynamic> data) async {
    try {
      await _api.dio.patch('/admin/menu-curation/$id', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> removeMenuConstraint(String id) async {
    try {
      await _api.delete('/admin/menu-curation/$id');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-17: Vendor Visibility (same endpoints as A-14) ─────────────

  Future<void> toggleVisibility(String mappingId, bool isVisible) async {
    try {
      await _api.dio.patch('/admin/tenant-vendor-mapping/$mappingId', data: {'is_visible': isVisible});
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-18: Promotions ─────────────────────────────────────────────

  Future<List<AdminPromotion>> getPromotions(String tenantId) async {
    try {
      final response = await _api.get('/admin/discovery/promotions', queryParameters: {'tenant_id': tenantId});
      final raw = response.data;
      final list = raw is List ? raw : (raw['data'] as List? ?? []);
      return list.map((j) => AdminPromotion.fromJson(j as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> createPromotion(Map<String, dynamic> data) async {
    try {
      await _api.post('/admin/discovery/promotions', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> updatePromotion(String id, Map<String, dynamic> data) async {
    try {
      await _api.dio.patch('/admin/discovery/promotions/$id', data: data);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> togglePromotion(String id, bool isActive) async {
    try {
      await _api.dio.patch('/admin/discovery/promotions/$id', data: {'is_active': isActive});
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> deletePromotion(String id) async {
    try {
      await _api.delete('/admin/discovery/promotions/$id');
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-19: Ratings Moderation ─────────────────────────────────────

  Future<List<AdminReview>> getReviews({bool? flagged, bool? hidden}) async {
    try {
      final params = <String, dynamic>{};
      if (flagged == true) params['flagged'] = 'true';
      if (hidden == true) params['hidden'] = 'true';
      final response = await _api.get('/admin/ratings', queryParameters: params);
      final raw = response.data;
      final list = raw is List ? raw : (raw['data'] as List? ?? []);
      return list.map((j) => AdminReview.fromJson(j as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> moderateReview(String id, bool isHidden, {String? reason}) async {
    try {
      await _api.dio.patch('/admin/ratings/$id/moderate', data: {
        'is_hidden': isHidden,
        if (reason != null) 'reason': reason,
      });
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<List<Map<String, dynamic>>> getReviewFlags(String reviewId) async {
    try {
      final response = await _api.get('/admin/ratings/$reviewId/flags');
      final raw = response.data;
      final list = raw is List ? raw : (raw['data'] as List? ?? []);
      return list.cast<Map<String, dynamic>>();
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── A-20: Discovery Analytics ────────────────────────────────────

  Future<DiscoveryAnalytics> getAnalytics(String tenantId, {String? from, String? to}) async {
    try {
      final params = <String, dynamic>{'tenant_id': tenantId};
      if (from != null) params['from'] = from;
      if (to != null) params['to'] = to;
      final response = await _api.get('/admin/discovery/analytics', queryParameters: params);
      return DiscoveryAnalytics.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  Future<void> exportAnalytics(String tenantId, {String? from, String? to}) async {
    try {
      final params = <String, dynamic>{'tenant_id': tenantId};
      if (from != null) params['from'] = from;
      if (to != null) params['to'] = to;
      await _api.get('/admin/discovery/analytics/export', queryParameters: params);
    } on DioException catch (e) {
      throw _parse(e);
    }
  }

  // ── Error parser ─────────────────────────────────────────────────

  Exception _parse(DioException e) {
    final data = e.response?.data;
    String message = 'Something went wrong.';
    if (data is Map<String, dynamic> && data['error'] != null) {
      message = data['error']['message']?.toString() ?? message;
    }
    return Exception(message);
  }
}
