/// REST path constants — User App endpoints only.
/// Must match BHOJAN API Contract documents at repo root.
class ApiEndpoints {
  // Base URL — overridden by AppConfig in real mode
  static const String baseUrl = 'http://13.232.126.171:3000';

  // ── Auth ──────────────────────────────────────────────────────────
  static const String register = '/auth/register'; // EP-01
  static const String otpVerify = '/auth/otp/verify'; // EP-02
  static const String loginPassword = '/auth/login/password'; // EP-03
  static const String loginOtpRequest = '/auth/login/otp-request';
  static const String tokenRefresh = '/auth/token/refresh'; // EP-04
  static const String logout = '/auth/logout'; // EP-05
  static const String getProfile = '/auth/me'; // EP-06
  static const String updateProfile = '/auth/profile'; // EP-07
  static const String uploadAvatar = '/auth/profile/avatar'; // EP-08
  static const String passwordResetRequest = '/auth/password/reset-request'; // EP-09
  static const String passwordResetVerify = '/auth/password/reset-verify'; // EP-10
  static const String contactChange = '/auth/contact/change'; // EP-11
  static const String contactVerify = '/auth/contact/verify'; // EP-12
  static const String deleteAccount = '/auth/account'; // EP-13
  static const String upgradeToEmployee = '/auth/upgrade-to-employee'; // EP-14
  static const String ssoGoogle = '/auth/sso/google'; // EP-15
  static const String ssoGoogleCallback = '/auth/sso/google/callback'; // EP-16
  static const String ssoInit = '/sso/init'; // EP-SSO-01

  // ── Tenants — Public ─────────────────────────────────────────────
  static const String tenants = '/tenants'; // EP-35
  static String tenantSettings(String id) => '/tenants/$id/settings'; // EP-36
  static const String tenantsValidate = '/tenants/validate'; // EP-37

  // ── Discovery — Sites ─────────────────────────────────────────
  static String tenantSites(String id) => '/tenants/$id/sites'; // EP-96
  static String siteVendors(String tenantId, String siteId) =>
      '/tenants/$tenantId/sites/$siteId/vendors'; // EP-97
  static const String defaultLocation = '/auth/profile/default-location'; // EP-98

  // ── Discovery — Tenant context (Module 2) ─────────────────────
  static const String discoveryDefaultTenant = '/discovery/default-tenant'; // EP-95b
  static const String discoveryRecentVendors = '/discovery/recent-vendors'; // EP-54

  // ── Discovery — Promotions ────────────────────────────────────
  static const String promotions = '/discovery/promotions'; // EP-55
  static String promotionClick(String id) => '/discovery/promotions/$id/click'; // EP-56
  static String promotionImpression(String id) => '/discovery/promotions/$id/impression';

  // ── Discovery — Favourites ────────────────────────────────────
  static const String favouriteVendors = '/discovery/favourites/vendors';

  // ── Discovery — Menu & search ─────────────────────────────────
  static const String vendorMenu = '/discovery/menu'; // EP-51
  static String discoveryItem(String id) => '/discovery/items/$id'; // EP-53
  static const String discoverySearch = '/discovery/search'; // EP-52

  // ── Ratings & reviews ─────────────────────────────────────────
  static String orderRatings(String orderId) => '/orders/$orderId/ratings'; // EP-68/69
  static const String myOrderRatings = '/orders/ratings/me'; // EP-70

  // ── Cart (EP-102 → EP-107) ────────────────────────────────────
  static const String cartGet = '/cart'; // EP-102 GET, EP-107 DELETE
  static const String cartAddItem = '/cart/items'; // EP-102 POST
  static String cartUpdateItem(String id) => '/cart/items/$id'; // EP-103 PATCH
  static String cartRemoveItem(String id) => '/cart/items/$id'; // EP-104 DELETE
  static const String cartClear = '/cart'; // EP-105 DELETE ?vendor_id=
  static const String cartTaxRules = '/cart/tax-rules'; // EP-106

  // ── User Orders (EP-108 → EP-114) ─────────────────────────────
  static const String placeOrder = '/orders'; // EP-108 POST
  static const String ordersList = '/orders'; // EP-109 GET
  static String orderById(String id) => '/orders/$id'; // EP-110 GET
  static String orderEdit(String id) => '/orders/$id/edit'; // EP-111 PATCH
  static String orderCancel(String id) => '/orders/$id/cancel'; // EP-112 PATCH
  static String orderTrack(String id) => '/orders/$id/track'; // EP-113 GET
  static String orderRate(String id) => '/orders/$id/rate'; // EP-114 POST

  // ── Notifications (EP-143 → EP-147) ───────────────────────────
  static const String notifications = '/notifications'; // EP-144 GET
  static const String notificationsRegisterDevice = '/notifications/register-device'; // EP-143 POST
  static const String notificationsUnregisterDevice = '/notifications/register-device';
  static String notificationMarkRead(String id) => '/notifications/$id/read'; // EP-145 PATCH
  static const String notificationsMarkAllRead = '/notifications/read-all'; // EP-146 PATCH
  static const String notificationsClearAll = '/notifications/clear-all';
  static const String notificationPreferences = '/notifications/preferences'; // EP-147 GET/PATCH

  // ── Recurring Orders (EP-116 → EP-122) ─────────────────────────
  static const String recurringOrdersList = '/recurring-orders'; // EP-116 GET
  static const String recurringOrderCreate = '/recurring-orders'; // EP-116 POST
  static String recurringOrderById(String id) => '/recurring-orders/$id'; // EP-117 GET
  static String recurringOrderUpdate(String id) => '/recurring-orders/$id'; // EP-118 PATCH
  static String recurringOrderPause(String id) => '/recurring-orders/$id/pause'; // EP-121 PATCH
  static String recurringOrderResume(String id) => '/recurring-orders/$id/resume'; // EP-122 PATCH
  static String recurringOrderCancel(String id) => '/recurring-orders/$id'; // EP-119 DELETE
}
