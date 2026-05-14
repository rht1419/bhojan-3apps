/// Model for a Tenant Site (cafeteria/floor location).
/// Matches EP-96 GET /tenants/:tenantId/sites response shape.
class TenantSiteModel {
  final String id;
  final String tenantId;
  final String name; // "Capgemini B6 - 1st Floor"
  final String? city; // "Mumbai"
  final String? building; // "B6"
  final String? floor; // "1st Floor"
  final int displayOrder;
  final int vendorCount;

  TenantSiteModel({
    required this.id,
    required this.tenantId,
    required this.name,
    this.city,
    this.building,
    this.floor,
    this.displayOrder = 0,
    this.vendorCount = 0,
  });

  /// [tenantIdFallback] is used when the API omits `tenant_id` on each site (EP-96).
  factory TenantSiteModel.fromJson(
    Map<String, dynamic> json, {
    String? tenantIdFallback,
  }) {
    return TenantSiteModel(
      id: json['id'] as String,
      tenantId: json['tenant_id'] as String? ?? tenantIdFallback ?? '',
      name: json['name'] as String,
      city: json['city'] as String?,
      building: json['building'] as String?,
      floor: json['floor'] as String?,
      displayOrder: json['display_order'] as int? ?? 0,
      vendorCount: json['vendor_count'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tenant_id': tenantId,
      'name': name,
      'city': city,
      'building': building,
      'floor': floor,
      'display_order': displayOrder,
      'vendor_count': vendorCount,
    };
  }
}

/// Persisted location state after user selects a site.
class LocationState {
  final String tenantId;
  final String tenantName;
  final String siteId;
  final String siteName;
  final String city;

  const LocationState({
    required this.tenantId,
    required this.tenantName,
    required this.siteId,
    required this.siteName,
    required this.city,
  });

  factory LocationState.fromJson(Map<String, dynamic> json) {
    return LocationState(
      tenantId: json['tenant_id'] as String,
      tenantName: json['tenant_name'] as String,
      siteId: json['site_id'] as String,
      siteName: json['site_name'] as String,
      city: json['city'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'tenant_id': tenantId,
      'tenant_name': tenantName,
      'site_id': siteId,
      'site_name': siteName,
      'city': city,
    };
  }
}
