/// REST path constants — Vendor App endpoints only.
/// Must match BHOJAN API Contract documents at repo root.
class ApiEndpoints {
  // Base URL — overridden by AppConfig in real mode
  static const String baseUrl = 'http://13.232.126.171:3000';

  // ── Auth ──────────────────────────────────────────────────────────
  static const String tokenRefresh = '/auth/token/refresh'; // EP-04
  static const String logout = '/auth/logout'; // EP-05

  // ── Tenants — Public ─────────────────────────────────────────────
  static const String tenants = '/tenants'; // EP-35

  // ── Vendor Auth ──────────────────────────────────────────────────
  static const String vendorSelfRegister = '/vendor/auth/register';
  static const String vendorRequestOtp = '/vendor/auth/request-otp';
  static const String vendorVerifyOtp = '/vendor/auth/verify-otp';
  static const String vendorActivate = '/vendor/auth/activate';
  static const String vendorLogin = '/vendor/auth/login';
  static const String vendorProfile = '/vendor/auth/profile';
  static const String getProfile = '/vendor/auth/profile'; // Alias
  static const String vendorDocuments = '/vendor/auth/documents';

  // ── Vendor Dashboard & Menu ──────────────────────────────────────
  static const String vendorDashboard = '/vendor/dashboard';
  static const String vendorMenuCategories = '/vendor/menu/categories';
  static String vendorCategory(String id) => '/vendor/menu/categories/$id';
  static const String vendorMenuItems = '/vendor/menu/items';
  static String vendorMenuItem(String id) => '/vendor/menu/items/$id';
  static String vendorMenuItemOos(String id) => '/vendor/menu/items/$id/oos';

  // ── Vendor Orders ────────────────────────────────────────────────
  static const String vendorOrders = '/vendor/orders';
  static String vendorOrderById(String id) => '/vendor/orders/$id';
  static String vendorOrderAccept(String id) => '/vendor/orders/$id/accept';
  static String vendorOrderReject(String id) => '/vendor/orders/$id/reject';
  static String vendorOrderPrepare(String id) => '/vendor/orders/$id/prepare';
  static String vendorOrderReady(String id) => '/vendor/orders/$id/ready';
  static String vendorOrderComplete(String id) => '/vendor/orders/$id/complete';
  static String vendorOrderStatus(String id) => '/vendor/orders/$id/status';
  static String vendorOrderEta(String id) => '/vendor/orders/$id/eta';
  static String vendorOrderRush(String id) => '/vendor/orders/$id/rush';
  static const String vendorBulkAccept = '/vendor/orders/bulk-accept';
  static const String vendorOrderStats = '/vendor/orders/stats';
  static String vendorOrderEdit(String id) => '/vendor/orders/$id/edit';

  // ── Vendor Kitchen (KDS) ─────────────────────────────────────────
  static const String vendorKitchenActive = '/vendor/kitchen/active';
  static const String vendorKitchenBatches = '/vendor/kitchen/batches';
  static String vendorKitchenBatchComplete(String id) => '/vendor/kitchen/batches/$id/complete';
  static const String vendorBatchSummary = '/vendor/kitchen/batch';
  static const String vendorBatchStatus = '/vendor/kitchen/batch/status';

  // ── Vendor Settings ──────────────────────────────────────────────
  static const String vendorOrderLimits = '/vendor/settings/limits';
  static const String vendorNotifications = '/vendor/settings/notifications';
  static const String vendorSettingsNotifications = '/vendor/settings/notifications';
  static const String vendorNotificationsTest = '/vendor/settings/notifications/test';
  static const String vendorOperatingHours = '/vendor/settings/hours';
  static const String vendorHolidays = '/vendor/settings/holidays';
  static const String vendorSettingsCapacity = '/vendor/settings/capacity';
  static const String vendorSettingsOrderLimits = '/vendor/settings/limits';
  static const String vendorCapacityCheck = '/vendor/settings/capacity/check';
  
  // ── Vendor Subscriptions ─────────────────────────────────────────
  static const String vendorSubscriptions = '/vendor/subscriptions';
  static String vendorSubscriptionPause(String id) => '/vendor/subscriptions/$id/pause';
  static String vendorSubscriptionResume(String id) => '/vendor/subscriptions/$id/resume';
}


