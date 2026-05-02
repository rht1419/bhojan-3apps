import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/interceptors/auth_interceptor.dart';
import '../../../../core/api/interceptors/error_interceptor.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../core/config/app_config.dart';
import '../services/admin_discovery_service_interface.dart';
import '../services/real_admin_discovery_service.dart';
import '../services/mock_admin_discovery_service.dart';

final adminDiscoveryServiceProvider = Provider<AdminDiscoveryServiceInterface>((ref) {
  // Always return mock service for now since backend is not yet implemented
  return MockAdminDiscoveryService();
});
