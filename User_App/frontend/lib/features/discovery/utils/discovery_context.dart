import '../../auth/models/user_model.dart';
import '../models/tenant_site_model.dart';

/// Resolves tenant/site for discovery APIs (EP-96/97).
/// For employees (`USER`), `user.tenantId` is authoritative. Persisted
/// [saved] is only used when its tenant matches, so a stale guest/other-company
/// location cannot drive vendor lists after login.
String discoveryTenantId(UserModel? user, LocationState? saved) {
  if (user?.role == 'USER' && (user?.tenantId?.isNotEmpty ?? false)) {
    return user!.tenantId!;
  }
  return saved?.tenantId ?? user?.tenantId ?? '';
}

/// Site ID for discovery calls; empty string means caller should treat as missing.
String discoverySiteId(UserModel? user, LocationState? saved) {
  if (user?.role == 'USER' && (user?.tenantId?.isNotEmpty ?? false)) {
    if (saved != null && saved.tenantId == user!.tenantId) {
      return saved.siteId;
    }
    return '';
  }
  return saved?.siteId ?? '';
}
