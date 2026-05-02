import '../models/admin_discovery_models.dart';

abstract class AdminDiscoveryServiceInterface {
  // A-13: Sites
  Future<List<TenantSite>> getSites(String tenantId);
  Future<TenantSite> createSite(String tenantId, CreateSiteDto dto);
  Future<TenantSite> updateSite(String tenantId, String siteId, Map<String, dynamic> data);
  Future<void> deactivateSite(String tenantId, String siteId);

  // A-14: Tenant-Vendor Assignment
  Future<List<TenantVendorMapping>> getAssignments(String tenantId);
  Future<List<Map<String, dynamic>>> getUnassignedVendors(String tenantId);
  Future<void> assignVendor(Map<String, dynamic> data);
  Future<void> updateAssignment(String id, Map<String, dynamic> data);
  Future<void> removeAssignment(String id);

  // A-15: Discovery Config
  Future<DiscoveryConfig> getDiscoveryConfig(String tenantId);
  Future<void> updateDiscoveryConfig(String tenantId, DiscoveryConfig config);

  // A-16: Menu Curation
  Future<List<MenuCurationItem>> getMenuCuration(String tenantId);
  Future<void> setMenuConstraint(Map<String, dynamic> data);
  Future<void> updateMenuConstraint(String id, Map<String, dynamic> data);
  Future<void> removeMenuConstraint(String id);

  // A-17: Vendor Visibility
  Future<void> toggleVisibility(String mappingId, bool isVisible);

  // A-18: Promotions
  Future<List<AdminPromotion>> getPromotions(String tenantId);
  Future<void> createPromotion(Map<String, dynamic> data);
  Future<void> updatePromotion(String id, Map<String, dynamic> data);
  Future<void> togglePromotion(String id, bool isActive);
  Future<void> deletePromotion(String id);

  // A-19: Ratings Moderation
  Future<List<AdminReview>> getReviews({bool? flagged, bool? hidden});
  Future<void> moderateReview(String id, bool isHidden, {String? reason});
  Future<List<Map<String, dynamic>>> getReviewFlags(String reviewId);

  // A-20: Discovery Analytics
  Future<DiscoveryAnalytics> getAnalytics(String tenantId, {String? from, String? to});
  Future<void> exportAnalytics(String tenantId, {String? from, String? to});
}
