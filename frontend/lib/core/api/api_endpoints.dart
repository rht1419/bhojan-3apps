/// REST path constants. Module 2 (Discovery) EP comments must match
/// `BHOJAN_MODULE2_DISC_API_CONTRACTS.md` at repo root — not informal docs.
class ApiEndpoints {
  // Base URL — overridden by AppConfig in real mode
  static const String baseUrl = 'http://localhost:3000';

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
      '/vendor/auth/documents'; // Doc upload/list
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

  static const String delegates = '/admin/delegations'; // EP-30, EP-31
  static String delegateRevoke(String id) => '/admin/delegations/$id'; // EP-32
  static const String sessions = '/admin/sessions'; // EP-33
  static String sessionRevoke(String id) => '/admin/sessions/$id'; // EP-34

  // ── Tenants — Public ─────────────────────────────────────────────
  static const String tenants = '/tenants'; // EP-35
  static String tenantSettings(String id) => '/tenants/$id/settings'; // EP-36
  static const String tenantsValidate = '/tenants/validate'; // EP-37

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
}
