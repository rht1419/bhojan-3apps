import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/vendor_menu_model.dart';
import '../services/discovery_service.dart';

/// Parameters for fetching a vendor's menu.
class VendorMenuParams {
  final String vendorId;
  final String tenantId;

  VendorMenuParams({required this.vendorId, required this.tenantId});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VendorMenuParams &&
          vendorId == other.vendorId &&
          tenantId == other.tenantId;

  @override
  int get hashCode => Object.hash(vendorId, tenantId);
}

/// Provider that fetches a vendor's full menu (EP-51).
final vendorMenuProvider =
    FutureProvider.family<VendorMenuModel, VendorMenuParams>(
  (ref, params) async {
    final service = ref.read(discoveryServiceProvider);
    return await service.getVendorMenu(
      vendorProfileId: params.vendorId,
      tenantId: params.tenantId,
    );
  },
);
