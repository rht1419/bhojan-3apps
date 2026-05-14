/// REST path constants. Module 2 (Discovery) EP comments must match
/// `BHOJAN_MODULE2_DISC_API_CONTRACTS.md` at repo root — not informal docs.
class ApiEndpoints {
  // Base URL — overridden by AppConfig in real mode
  static const String baseUrl = 'http://187.127.160.79';

  // ── User App — Auth ──────────────────────────────────────────────
  static const String register = '/auth/register'; // EP-01
  static const String otpVerify = '/auth/otp/verify'; // EP-02
  static const String loginPassword = '/auth/login/password'; // EP-03
  static const String loginOtpRequest =
      '/auth/login/otp-request'; // Request OTP for login
  static const String tokenRefresh = '/auth/token/refresh'; // EP-04
  static const String logout = '/auth/logout'; // EP-05
  static const String getProfile = '/auth/me'; // EP-06
  static const String updateProfile = '/auth/profile'; // EP-07
  static const String uploadAvatar = '/auth/profile/avatar'; // EP-08
  static const String passwordResetRequest =
      '/auth/password/reset-request'; // EP-09
  static const String passwordResetVerify =
      '/auth/password/reset-verify'; // EP-10
  static const String contactChange = '/auth/contact/change'; // EP-11
  static const String contactVerify = '/auth/contact/verify'; // EP-12
  static const String deleteAccount = '/auth/account'; // EP-13
  static const String upgradeToEmployee = '/auth/upgrade-to-employee'; // EP-14
  static const String ssoGoogle = '/auth/sso/google'; // EP-15
  static const String ssoGoogleCallback = '/auth/sso/google/callback'; // EP-16
  static const String ssoInit = '/sso/init'; // EP-SSO-01

  // ── Vendor App — Auth ────────────────────────────────────────────
  static const String vendorSelfRegister = '/vendor/auth/register'; // Self-reg
  static const String vendorRequestOtp =
      '/vendor/auth/request-otp'; // Self-reg resend
  static const String vendorVerifyOtp =
      '/vendor/auth/verify-otp'; // Self-reg verify
  static const String vendorActivate = '/vendor/auth/activate'; // EP-17
  static const String vendorLogin = '/vendor/auth/login'; // EP-18
  static const String vendorProfile = '/vendor/auth/profile'; // EP-19

  // ── Admin App — Auth ─────────────────────────────────────────────
  static const String adminLogin = '/admin/auth/login'; // EP-20
  static const String adminPermissions = '/admin/auth/permissions'; // EP-21
  static const String auditLogs = '/admin/audit-logs'; // EP-22
  static const String auditLogsExport = '/admin/audit-logs/export'; // EP-23
  static const String employees = '/admin/employees';
  static const String bulkUpload = '/admin/employees/bulk-upload'; // EP-24
  static String employeeOffboard(String id) =>
      '/admin/employees/$id/offboard'; // EP-26
  static const String vendors = '/admin/vendors'; // EP-27
  static String vendorSuspend(String id) =>
      '/admin/vendors/$id/suspend'; // EP-28
  static String vendorReactivate(String id) =>
      '/admin/vendors/$id/reactivate'; // EP-29
  static const String vendorDocuments =
      '/vendor/auth/documents'; // Doc upload/list (vendor side)
  static String adminVendorDocuments(String id) =>
      '/admin/vendors/$id/documents';
  static String adminVendorDocumentVerify(String id, String docId) =>
      '/admin/vendors/$id/documents/$docId/verify';
  static String adminVendorSlots(String vendorId) =>
      '/admin/vendors/$vendorId/slots';
  static String adminVendorSlotById(String vendorId, String slotId) =>
      '/admin/vendors/$vendorId/slots/$slotId';
  static String adminVendorCategories(String vendorId) =>
      '/admin/vendors/$vendorId/categories';

  static String adminVendorCapacity(String vendorId) =>
      '/admin/vendors/$vendorId/capacity';

  static const String delegates = '/admin/delegations'; // EP-30, EP-31
  static String delegateRevoke(String id) => '/admin/delegations/$id'; // EP-32
  static const String sessions = '/admin/sessions'; // EP-33
  static String sessionRevoke(String id) => '/admin/sessions/$id'; // EP-34

  // ── Tenants — Public ─────────────────────────────────────────────
  static const String tenants = '/tenants'; // EP-35
  static String tenantSettings(String id) => '/tenants/$id/settings'; // EP-36
  static const String tenantsValidate = '/tenants/validate'; // EP-37

  // ── Admin Tenants — Protected ───────────────────────────────────
  static String adminTenantSettings(String id) => '/admin/tenants/$id/settings';
  static String adminTenantSites(String id) => '/admin/tenants/$id/sites';
  static String adminTenantSiteById(String tenantId, String siteId) => '/admin/tenants/$tenantId/sites/$siteId';

  // ── Discovery — Sites ─────────────────────────────────────────
  static String tenantSites(String id) => '/tenants/$id/sites'; // EP-96
  static String siteVendors(String tenantId, String siteId) =>
      '/tenants/$tenantId/sites/$siteId/vendors'; // EP-97
  static const String defaultLocation =
      '/auth/profile/default-location'; // EP-98

  // ── Discovery — Tenant context (Module 2) ─────────────────────
  static const String discoveryDefaultTenant =
      '/discovery/default-tenant'; // EP-95b
  static const String discoveryRecentVendors =
      '/discovery/recent-vendors'; // EP-54

  // ── Discovery — Promotions ────────────────────────────────────
  static const String promotions = '/discovery/promotions'; // EP-55
  static String promotionClick(String id) =>
      '/discovery/promotions/$id/click'; // EP-56
  static String promotionImpression(String id) =>
      '/discovery/promotions/$id/impression';

  // ── Discovery — Favourites ────────────────────────────────────
  /// GET list: EP-58 · POST add: EP-59 · DELETE …/vendors/:id: EP-60
  static const String favouriteVendors = '/discovery/favourites/vendors';

  // ── Discovery — Menu & search ─────────────────────────────────
  static const String vendorMenu = '/discovery/menu'; // EP-51
  static String discoveryItem(String id) =>
      '/discovery/items/$id'; // EP-53 (item detail)
  static const String discoverySearch = '/discovery/search'; // EP-52

  // ── Ratings & reviews — User ───────────────────────────────────
  static String orderRatings(String orderId) =>
      '/orders/$orderId/ratings'; // EP-68/69
  static const String myOrderRatings = '/orders/ratings/me'; // EP-70

  // ── Module 3 · Cart (EP-102 → EP-107) ────────────────────────
  static const String cartGet = '/cart'; // EP-102 GET, EP-107 DELETE (clear)
  static const String cartAddItem = '/cart/items'; // EP-102 POST
  static String cartUpdateItem(String id) => '/cart/items/$id'; // EP-103 PATCH
  static String cartRemoveItem(String id) => '/cart/items/$id'; // EP-104 DELETE
  static const String cartClear = '/cart'; // EP-105 DELETE ?vendor_id=
  static const String cartTaxRules = '/cart/tax-rules'; // EP-106

  // ── Module 3 · User Orders (EP-108 → EP-114) ─────────────────
  static const String placeOrder = '/orders'; // EP-108 POST
  static const String ordersList = '/orders'; // EP-109 GET
  static String orderById(String id) => '/orders/$id'; // EP-110 GET
  static String orderEdit(String id) => '/orders/$id/edit'; // EP-111 PATCH
  static String orderCancel(String id) => '/orders/$id/cancel'; // EP-112 PATCH
  static String orderTrack(String id) => '/orders/$id/track'; // EP-113 GET
  static String orderRate(String id) => '/orders/$id/rate'; // EP-114 POST

  // ── Module 3 · User Notifications (EP-143 → EP-147) ─────────────
  static const String notifications = '/notifications'; // EP-144 GET
  static const String notificationsRegisterDevice =
      '/notifications/register-device'; // EP-143 POST
  /// DELETE — drop this device's USER token (called on logout / role switch)
  /// so pushes addressed to the previous user no longer ring this phone.
  static const String notificationsUnregisterDevice =
      '/notifications/register-device';
  static String notificationMarkRead(String id) =>
      '/notifications/$id/read'; // EP-145 PATCH
  static const String notificationsMarkAllRead =
      '/notifications/read-all'; // EP-146 PATCH
  static const String notificationsClearAll =
      '/notifications/clear-all'; // DELETE — clear inbox for current user
  static const String notificationPreferences =
      '/notifications/preferences'; // EP-147 GET/PATCH

  // ── Module 3 · Recurring Orders (EP-116 → EP-122) ─────────────
  static const String recurringOrdersList = '/recurring-orders'; // EP-116 GET
  static const String recurringOrderCreate = '/recurring-orders'; // EP-116 POST
  static String recurringOrderById(String id) =>
      '/recurring-orders/$id'; // EP-117 GET
  static String recurringOrderUpdate(String id) =>
      '/recurring-orders/$id'; // EP-118 PATCH
  static String recurringOrderPause(String id) =>
      '/recurring-orders/$id/pause'; // EP-121 PATCH
  static String recurringOrderResume(String id) =>
      '/recurring-orders/$id/resume'; // EP-122 PATCH
  static String recurringOrderCancel(String id) =>
      '/recurring-orders/$id'; // EP-119 DELETE

  // ── Module 3 · Vendor Orders (EP-123 → EP-137) ────────────────
  static const String vendorOrders = '/vendor/orders'; // EP-123 GET
  static String vendorOrderById(String id) =>
      '/vendor/orders/$id'; // EP-124 GET
  static String vendorOrderStatus(String id) =>
      '/vendor/orders/$id/status'; // EP-125 PATCH
  static String vendorOrderEdit(String id) =>
      '/vendor/orders/$id/edit'; // EP-126 PATCH
  static String vendorOrderEta(String id) =>
      '/vendor/orders/$id/eta'; // EP-127 PATCH
  static String vendorOrderPriority(String id) =>
      '/vendor/orders/$id/priority'; // EP-128 PATCH
  static String vendorOrderRush(String id) =>
      '/vendor/orders/$id/rush'; // RUSH PATCH
  static const String vendorBulkAccept = '/vendor/orders/bulk-accept'; // EP-129 PUT
  static const String vendorBatchSummary =
      '/vendor/orders/batch-summary'; // EP-130 GET
  static const String vendorBatchStatus =
      '/vendor/orders/batch-status'; // EP-131 PUT
  static const String vendorOrderStats = '/vendor/orders/stats'; // EP-132 GET
  static const String vendorCapacityCheck =
      '/vendor/orders/capacity-check'; // EP-137 GET
  static const String vendorSettingsOrderLimits =
      '/vendor/settings/order-limits'; // EP-134 PATCH
  static const String vendorSettingsCapacity =
      '/vendor/settings/capacity'; // EP-135 PATCH
  /// EP-149 GET · EP-150 PATCH — vendor order alert / notification preferences (NOTIF-V01)
  static const String vendorSettingsNotifications =
      '/vendor/settings/notifications';
  /// EP-138 GET — recurring subscriptions visible to vendor
  static const String vendorSubscriptions = '/vendor/subscriptions';
  static String vendorSubscriptionPause(String id) =>
      '/vendor/subscriptions/$id/pause'; // EP-139
  static String vendorSubscriptionResume(String id) =>
      '/vendor/subscriptions/$id/resume'; // EP-140
  /// EP-148 POST — test push to registered vendor devices
  static const String vendorNotificationsTest = '/vendor/notifications/test';
  /// EP-148 POST — register FCM token for vendor app (app_type VENDOR)
  static const String vendorNotificationsRegisterDevice =
      '/vendor/notifications/register-device';
  /// DELETE — drop this device's VENDOR token on vendor logout.
  static const String vendorNotificationsUnregisterDevice =
      '/vendor/notifications/register-device';

  // ── Admin App — Orders (EP-151 → EP-156) ────────────────────────
  static const String adminOrders = '/admin/orders'; // EP-151 GET
  static const String adminOrdersAnalytics = '/admin/orders/analytics'; // EP-156 GET
  static String adminOrderById(String id) => '/admin/orders/$id'; // EP-153 GET
  static String adminOrderStatus(String id) => '/admin/orders/$id/status'; // EP-154 PATCH
  static String adminOrderRefund(String id) => '/admin/orders/$id/refund'; // EP-155 POST
  static String adminOrderNotes(String id) => '/admin/orders/$id/notes'; // EP-156 POST

  // ── Admin App — Notifications & Broadcasts (EP-157 → EP-159) ──
  static const String adminBroadcast = '/admin/notifications/broadcast'; // EP-157 POST
  static const String adminBroadcasts = '/admin/notifications/broadcasts'; // EP-158 GET
  static String adminBroadcastReport(String id) =>
      '/admin/notifications/broadcasts/$id/report'; // EP-159 GET
  static const String adminBroadcastTargetCount =
      '/admin/notifications/target-count'; // NOTIF-A02

  // ── Admin App — Analytics (EP-160+) ──────────────────────────────
  static const String adminRecurringAnalytics =
      '/admin/analytics/recurring-summary'; // EP-160 GET
  static const String adminNotifAnalytics =
      '/admin/analytics/notifications'; // NOTIF-A02
  static const String adminNotifAnalyticsExport =
      '/admin/analytics/notifications/export'; // NOTIF-A02
}





