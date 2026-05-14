import 'package:vendor_app/core/api/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/vendor_auth_provider.dart';
import '../services/vendor_menu_api_service.dart';

final vendorMenuApiProvider = Provider<VendorMenuApiService>((ref) {
  final client = ref.watch(apiClientProvider);
  return VendorMenuApiService(client);
});


