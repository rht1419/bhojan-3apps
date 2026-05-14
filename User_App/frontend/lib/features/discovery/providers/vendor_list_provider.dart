import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/vendor_card_model.dart';
import '../models/promotion_model.dart';
import '../services/discovery_service.dart';

// ── Filter State ────────────────────────────────────────────────────

enum VendorFilter { all, openNow, veg, nonVeg, topRated }

final activeFilterProvider =
    StateProvider<VendorFilter>((ref) => VendorFilter.all);

// ── Vendor List Provider ────────────────────────────────────────────

class VendorListParams {
  final String tenantId;
  final String siteId;
  final VendorFilter filter;

  VendorListParams({
    required this.tenantId,
    required this.siteId,
    this.filter = VendorFilter.all,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VendorListParams &&
          tenantId == other.tenantId &&
          siteId == other.siteId &&
          filter == other.filter;

  @override
  int get hashCode => Object.hash(tenantId, siteId, filter);
}

final vendorListProvider =
    FutureProvider.family<List<VendorCardModel>, VendorListParams>(
  (ref, params) async {
    final service = ref.read(discoveryServiceProvider);

    String? foodType;
    bool? isOpen;
    String? sortBy;

    switch (params.filter) {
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

    return await service.getVendors(
      tenantId: params.tenantId,
      siteId: params.siteId,
      foodType: foodType,
      isOpen: isOpen,
      sortBy: sortBy,
    );
  },
);

// ── Promotions Provider ─────────────────────────────────────────────

class PromotionsParams {
  final String tenantId;
  final String siteId;

  PromotionsParams({required this.tenantId, required this.siteId});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PromotionsParams &&
          tenantId == other.tenantId &&
          siteId == other.siteId;

  @override
  int get hashCode => Object.hash(tenantId, siteId);
}

final promotionsProvider =
    FutureProvider.family<List<PromotionModel>, PromotionsParams>(
  (ref, params) async {
    final service = ref.read(discoveryServiceProvider);
    return await service.getPromotions(
      tenantId: params.tenantId,
      siteId: params.siteId,
    );
  },
);
